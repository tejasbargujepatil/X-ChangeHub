update public.plans set amount_paise=49900 where id='premium' and days=30;
alter table public.prepaid_receipts add column amount_paise integer not null default 29900;
alter table public.prepaid_receipts alter column amount_paise set default 49900;

-- One unique, verified add-on receipt per pass. No client writes.
create table public.interview_hours(
 receipt text primary key check(length(trim(receipt))>0),
 member uuid references public.profiles on delete set null,
 issued timestamptz not null default now(),
 started timestamptz,
 revoked boolean not null default false
);
create index interview_hours_member on public.interview_hours(member,issued);
alter table public.interview_hours enable row level security;
revoke all on public.interview_hours from public,anon,authenticated;
grant select,insert,update on public.interview_hours to service_role;

create table public.interview_meter(
 member uuid primary key references public.profiles on delete cascade,
 day date not null, used int not null, last_turn timestamptz not null
);
alter table public.interview_meter enable row level security;
revoke all on public.interview_meter from public,anon,authenticated;
grant select,insert,update on public.interview_meter to service_role;
create function public.interview_turn(actor uuid,input_bytes int,advanced boolean default false,activate boolean default false) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 today date:=(now() at time zone 'Asia/Kolkata')::date;
 pass_end timestamptz; pending_pass text; paid boolean; n int; policy public.ops_policy; totals public.ops_usage;
begin
 if input_bytes is null or input_bytes not between 1 and 140000 then return '{"paused":true}'; end if;
 select * into policy from public.ops_policy where singleton for share;
 if not found or not policy.ai then return '{"paused":true}'; end if;
 insert into public.ops_usage(day) values(today) on conflict do nothing;
 select * into totals from public.ops_usage where day=today for update;
 if (policy.daily_limit>0 and totals.charged+200>policy.daily_limit)
 or (policy.spend_cents>0 and (totals.inputs+input_bytes)*14+(totals.charged+200)*40>policy.spend_cents::bigint*1000000)
 then return '{"paused":true}'; end if;
 select exists(select from public.subscriptions where user_id=actor and expires_at>now()) into paid;
 if advanced then
  if not paid then return '{"upgrade":true}'; end if;
  select started+interval '1 hour' into pass_end from public.interview_hours
   where member=actor and not revoked and started<=now() and started>now()-interval '1 hour'
   order by started desc limit 1 for update;
  if pass_end is null then
   if not coalesce(activate,false) then return '{"expired":true}'; end if;
   select receipt into pending_pass from public.interview_hours where member=actor and not revoked and started is null
   order by issued,receipt limit 1 for update;
   if pending_pass is null then return '{"upgrade":true}'; end if;
  end if;
 end if;
 insert into public.interview_meter as m values(actor,today,case when paid then 0 else 200 end,now())
 on conflict(member) do update set day=today,last_turn=now(),
 used=(case when m.day=today then m.used else 0 end)+(case when paid then 0 else 200 end)
 where m.last_turn<=now()-interval '5 seconds' and (paid or m.day<>today or m.used<1000)
 returning used into n;
 if n is null then
   if not paid and exists(select from public.interview_meter where member=actor and day=today and used>=1000)
   then return '{"limit":true}'; end if;
   return '{"wait":true}';
 end if;
 if pending_pass is not null then
  update public.interview_hours set started=now() where receipt=pending_pass;
  pass_end:=now()+interval '1 hour';
 end if;
 update public.ops_usage set charged=charged+200,inputs=inputs+input_bytes,chats=chats+1,
 free_tokens=free_tokens+case when paid then 0 else 200 end,
 paid_tokens=paid_tokens+case when paid then 200 else 0 end where day=today;
 return jsonb_build_object('passEnd',pass_end,'premium',paid,'left',case when not paid then 1000-n end);
end $$;
revoke all on function public.interview_turn(uuid,int,boolean,boolean) from public,anon,authenticated;
grant execute on function public.interview_turn(uuid,int,boolean,boolean) to service_role;

-- Reserved prefix for individually priced interview slots.
create or replace function public.start_purchase(actor uuid, product text, is_plan boolean, quoted int, allow_test boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 l public.listings%rowtype; plan public.plans%rowtype; p public.payments%rowtype;
 paid boolean; amount integer; deadline timestamptz:=now()+interval '15 minutes';
begin
 perform pg_advisory_xact_lock(hashtextextended(actor::text,1));
 select exists(select 1 from public.subscriptions where user_id=actor and expires_at>now()) into paid;
 if is_plan then
   if paid then return '{"state":"active"}'; end if;
   select * into plan from public.plans where id=product and active and days>0 and amount_paise>0 for share;
   if not found then return '{"state":"unavailable"}'; end if;
   amount:=plan.amount_paise;
 else
   select * into l from public.listings where id=product::uuid and published and host_id is not null and starts_at>now() for update;
   if not found then return '{"state":"unavailable"}'; end if;
   if l.host_id=actor or exists(select 1 from public.bookings where user_id=actor and listing_id=l.id and confirmed)
     then return '{"state":"booked"}'; end if;
   amount:=case when paid and not (l.kind='mentor' and l.title ilike 'Interview:%') then 0 else l.amount_paise end;
   deadline:=least(deadline,l.starts_at);
 end if;
 if amount>0 and (not allow_test or quoted is distinct from amount) then return '{"state":"unavailable"}'; end if;
 select * into p from public.payments where user_id=actor and (listing_id=l.id or plan_id=plan.id)
 and (state='review' or (state='pending' and hold_until>now())) order by created_at desc limit 1 for update;
 if found then
   if p.state='review' then return '{"state":"review"}'; end if;
   if amount>0 then
     if p.amount_paise<>amount or p.provider_order is null or not p.sandbox then return '{"state":"waiting"}'; end if;
     return jsonb_build_object('state','checkout','id',p.id,'order',p.provider_order,'amount',amount);
   end if;
   update public.payments set hold_until=now() where id=p.id;
 end if;
 if not is_plan then
   if (select count(*) from public.bookings where listing_id=l.id and confirmed)+
      (select count(*) from public.payments where listing_id=l.id and state='pending' and hold_until>now())>=coalesce(l.capacity,10000)
   then return '{"state":"full"}'; end if;
   if amount=0 then
     insert into public.bookings(listing_id,user_id,confirmed) values(l.id,actor,true)
     on conflict(listing_id,user_id) do update set confirmed=true,booked_at=now();
     return '{"state":"booked"}';
   end if;
 end if;
 if amount<100 or deadline<now()+interval '1 minute' then return '{"state":"unavailable"}'; end if;
 if (select count(*) from public.payments where user_id=actor and created_at>now()-interval '15 minutes')>=5 then return '{"state":"limited"}'; end if;
 insert into public.payments(id,user_id,listing_id,plan_id,amount_paise,hold_until,plan_days,sandbox)
 values(gen_random_uuid()::text,actor,l.id,plan.id,amount,deadline,plan.days,true) returning * into p;
 return jsonb_build_object('state','create','id',p.id,'amount',amount);
end $$;
create table public.interview_briefs(
 slot uuid primary key references public.listings on delete cascade,
 candidate uuid not null references public.profiles on delete cascade,
 reviewer uuid not null references public.profiles on delete cascade,
 brief text not null check(length(brief) between 1 and 7000),
 expires timestamptz not null
);
alter table public.interview_briefs enable row level security;
revoke all on public.interview_briefs from public,anon,authenticated;
grant select,insert,update,delete on public.interview_briefs to service_role;
create function public.interview_brief(actor uuid,item uuid,op text,content text) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare l public.listings%rowtype; candidate_id uuid; result text;
begin
 if op='remove' then
  delete from public.interview_briefs where slot=item and candidate=actor;
  return '{"ok":true}';
 end if;
 select * into l from public.listings where id=item and kind='mentor' and title ilike 'Interview:%'
 and published and capacity=1 and starts_at+interval '2 hours'>now() and host_id is not null;
 if not found then return '{"denied":true}'; end if;
 select user_id into candidate_id from public.bookings where listing_id=item and confirmed;
 if candidate_id is null then return '{"denied":true}'; end if;
 if op='share' and actor=candidate_id and l.host_id<>actor then
  insert into public.interview_briefs values(item,actor,l.host_id,content,least(l.starts_at+interval '1 hour',now()+interval '7 days'))
  on conflict(slot) do update set brief=excluded.brief,expires=excluded.expires,candidate=excluded.candidate,reviewer=excluded.reviewer;
  return '{"ok":true}';
 elsif op='read' and actor=l.host_id then
  select brief into result from public.interview_briefs where slot=item and candidate=candidate_id and reviewer=actor and expires>now();
  return jsonb_build_object('brief',result);
 end if;
 return '{"denied":true}';
end $$;
revoke all on function public.interview_brief(uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function public.interview_brief(uuid,uuid,text,text) to service_role;

create or replace function public.session_catalog(actor uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(r) order by r.starts_at,r.id),'[]') from (
 select l.id,l.title,l.description,l.kind,l.amount_paise,l.starts_at,
 l.host_id=actor as hosting,coalesce(b.confirmed,false) as booked,
 now() between l.starts_at-(case when (l.kind='mentor' and l.title ilike 'Interview:%') then interval '0 minutes' else interval '15 minutes' end) and l.starts_at+(case when (l.kind='mentor' and l.title ilike 'Interview:%') then interval '1 hour' else interval '2 hours' end) as joinable,
 exists(select 1 from public.payments p where p.user_id=actor and p.listing_id=l.id and p.state='pending' and p.hold_until>now()) as reserved,
 greatest(0,coalesce(l.capacity,10000)-
 (select count(*) from public.bookings z where z.listing_id=l.id and z.confirmed)-
 (select count(*) from public.payments p where p.listing_id=l.id and p.state='pending' and p.hold_until>now())) as seats
 from public.listings l left join public.bookings b on b.listing_id=l.id and b.user_id=actor
 where l.published and l.host_id is not null and l.starts_at>now()-(case when (l.kind='mentor' and l.title ilike 'Interview:%') then interval '1 hour' else interval '2 hours' end)
 and (l.starts_at>now() or l.host_id=actor or b.confirmed)
 order by (l.host_id=actor or coalesce(b.confirmed,false)) desc,l.starts_at,l.id limit 200
 ) r
$$;
create or replace function public.session_access(actor uuid, item uuid, category text)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('host',host_id=actor,'expires',floor(extract(epoch from starts_at+(case when (l.kind='mentor' and l.title ilike 'Interview:%') then interval '1 hour' else interval '2 hours' end))))
 from public.listings l where id=item and published and host_id is not null
 and category=case when l.kind='mentor' then 'mentor' else 'event' end
 and now() >= starts_at-(case when (l.kind='mentor' and l.title ilike 'Interview:%') then interval '0 minutes' else interval '15 minutes' end) and now()<starts_at+(case when (l.kind='mentor' and l.title ilike 'Interview:%') then interval '1 hour' else interval '2 hours' end)
 and (host_id=actor or exists(select 1 from public.bookings b where b.user_id=actor and b.listing_id=l.id and b.confirmed))
$$;
