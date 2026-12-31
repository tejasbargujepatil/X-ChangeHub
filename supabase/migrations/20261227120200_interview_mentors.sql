create or replace function public.staff_console(p_uid text,p_email text,p_verified boolean,p_command jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 section text:=coalesce(p_command->>'section','all');
 skip_rows int:=greatest(0,coalesce((p_command->>'offset')::int,0));
 q text:=lower(left(trim(coalesce(p_command->>'query','')),120));
 mentor_id uuid; actor_id uuid; op text:=p_command->>'action'; target_id uuid; days int; msg text; status text;
begin
 select s.user_id into actor_id from public.staff_roles s
 join public.identity_map m on m.user_id=s.user_id
 join auth.users u on u.id=s.user_id
 where s.role='admin' and m.firebase_uid=p_uid and lower(u.email)=lower(p_email);
 if actor_id is null then return '{"access":"member"}'; end if;
 if p_verified is not true then return '{"access":"verify"}'; end if;
 if op='access' then return '{"access":"admin"}'; end if;
 if op='dashboard' then
 return jsonb_build_object('access','admin',
 'members',(select count(*) from public.profiles),
 'active',(select count(*) from public.subscriptions where expires_at>now()),
 'open',(select count(*) from public.support_tickets where coalesce(payload->>'status','Open')='Open'),
 'users',case when section in ('all','users') then coalesce((select jsonb_agg(to_jsonb(r)) from (
 select p.id,p.display_name as name,u.email,s.expires_at as expires,coalesce(s.expires_at>now(),false) as premium
 from public.profiles p join auth.users u on u.id=p.id left join public.subscriptions s on p.id=s.user_id
 where q='' or strpos(lower(concat_ws(' ',p.display_name,u.email)),q)>0
 order by p.display_name,p.id limit 26 offset skip_rows) r),'[]') else '[]'::jsonb end,
 'tickets',case when section in ('all','tickets') then coalesce((select jsonb_agg(to_jsonb(r)) from (
 select t.id,p.display_name as name,u.email,t.payload->>'message' as message,t.payload->>'reply' as reply,
 coalesce(t.payload->>'status','Open') as status,t.created_at as created,t.revision,t.payload->>'post' as post,
 (select d.payload->>'body' from public.discussions d where d.id=(t.payload->>'post')::uuid) as reported_body,
 (select d.hidden from public.discussions d where d.id=(t.payload->>'post')::uuid) as hidden
 from public.support_tickets t join public.profiles p on t.user_id=p.id join auth.users u on p.id=u.id
 where q='' or strpos(lower(concat_ws(' ',t.id,p.display_name,u.email,t.payload->>'message',coalesce(t.payload->>'status','Open'))),q)>0
 order by coalesce(t.payload->>'status','Open'),t.created_at desc,t.id limit 26 offset skip_rows) r),'[]') else '[]'::jsonb end,
 'materials',case when section in ('all','materials') then coalesce((select jsonb_agg(to_jsonb(r)) from (
 select m.*,l.id is not null as bookable,l.capacity,l.amount_paise,
 case when l.kind='mentor' and l.title ilike 'Interview:%' then (select email from auth.users where id=l.host_id) end as mentor_email
 from public.premium_materials m left join public.listings l on l.id=m.id
 where q='' or strpos(lower(concat_ws(' ',m.title,m.kind,m.details)),q)>0 order by m.updated_at desc,m.id limit 26 offset skip_rows) r),'[]') else '[]'::jsonb end,
 'activity',case when section in ('all','activity') then coalesce((select jsonb_agg(to_jsonb(r)) from (
 select a.action,a.target,a.created_at from public.audit_log a
 where q='' or strpos(lower(concat_ws(' ',a.action,a.target)),q)>0 order by a.created_at desc,a.id limit 26 offset skip_rows) r),'[]') else '[]'::jsonb end);
 end if;
 if op='thread' then
 return jsonb_build_object('access','admin','messages',public.ticket_page((p_command->>'id')::uuid,skip_rows));
 end if;
 target_id:=(p_command->>'id')::uuid;
 if op='grant' then
 days:=(p_command->>'days')::integer;
 if days is null or days not between 1 and 365 then raise exception 'Invalid duration'; end if;
 insert into public.subscriptions as s(user_id,expires_at) values(target_id,now()+days*interval '1 day')
 on conflict(user_id) do update set expires_at=greatest(now(),s.expires_at)+days*interval '1 day';
 elsif op='revoke' then
 update public.subscriptions set expires_at=now() where user_id=target_id and expires_at>now();
 if not found then raise exception 'No active subscription'; end if;
 elsif op='reply' then
 msg:=trim(p_command->>'reply'); status:=p_command->>'status';
 if msg is null or length(msg) not between 1 and 3000 or status is null or status not in ('Open','Resolved') then raise exception 'Invalid reply'; end if;
 update public.support_tickets set revision=revision+1,payload=payload||jsonb_build_object('reply',msg,'status',status,'repliedAt',now())
 where id=target_id and revision=coalesce((p_command->>'revision')::int,0);
 if not found then return '{"access":"admin","conflict":true}'; end if;
 insert into public.ticket_messages(ticket,staff,body) values(target_id,true,msg);
 if p_command ? 'hidePost' then
   update public.discussions set hidden=(p_command->>'hidePost')::boolean
    where id=(select (payload->>'post')::uuid from public.support_tickets where id=target_id)
    and hidden is distinct from (p_command->>'hidePost')::boolean;
   if found then
     insert into public.audit_log(actor,action,target) values(actor_id,case when (p_command->>'hidePost')::boolean then 'hide discussion' else 'restore discussion' end,target_id::text);
   end if;
 end if;
 elsif op='save' then
 if target_id is null then
 insert into public.premium_materials(kind,title,details,url,starts_at,published)
 values(p_command->>'kind',p_command->>'title',p_command->>'details',nullif(p_command->>'url',''),
 (p_command->>'starts_at')::timestamptz,(p_command->>'published')::boolean) returning id into target_id;
 else
 update public.premium_materials set kind=p_command->>'kind',title=p_command->>'title',
 details=p_command->>'details',url=nullif(p_command->>'url',''),starts_at=(p_command->>'starts_at')::timestamptz,
 published=(p_command->>'published')::boolean,updated_at=now() where id=target_id;
 if not found then raise exception 'Unknown entry'; end if;
 end if;
 if coalesce((p_command->>'bookable')::boolean,false) then
   if p_command->>'kind' not in ('Workshop','Training','Mentorship','Meetup') or p_command->>'starts_at' is null
      or coalesce((p_command->>'capacity')::int,0) not between 1 and 10000
      or coalesce((p_command->>'amount_paise')::int,-1) not between 0 and 100000000
      or (p_command->>'amount_paise')::int between 1 and 99
      or (p_command->>'kind'='Mentorship' and (p_command->>'capacity')::int<>1)
      then raise exception 'Invalid session'; end if;
   perform 1 from public.listings where id=target_id for update;
   if found and (exists(select 1 from public.bookings where listing_id=target_id and confirmed) or
      exists(select 1 from public.payments where listing_id=target_id and state='pending' and hold_until>now()))
      then raise exception 'Reserved session is locked'; end if;
   if p_command->>'kind'='Mentorship' and p_command->>'title' ilike 'Interview:%' then
     if nullif(trim(p_command->>'mentor_email'),'') is not null then
       select u.id into strict mentor_id from auth.users u join public.identity_map i on i.user_id=u.id
       where lower(u.email)=lower(trim(p_command->>'mentor_email')) and not exists
       (select from public.member_controls mc where mc.member=u.id and (mc.removed or mc.restricted_until>now()));
     else
       select host_id into mentor_id from public.listings where id=target_id;
       if mentor_id is null then raise exception 'Choose a mentor'; end if;
     end if;
     perform 1 from public.profiles where id=mentor_id for update;
     if (p_command->>'published')::boolean and exists(select from public.listings
       where id<>target_id and host_id=mentor_id and published and kind='mentor' and title ilike 'Interview:%'
       and abs(extract(epoch from starts_at-(p_command->>'starts_at')::timestamptz))<3600)
     then raise exception 'Mentor already scheduled'; end if;
   end if;
   insert into public.listings(id,kind,title,description,starts_at,capacity,amount_paise,premium_only,published,host_id)
    values(target_id,case when p_command->>'kind'='Mentorship' then 'mentor' else lower(p_command->>'kind') end,
    p_command->>'title',p_command->>'details',(p_command->>'starts_at')::timestamptz,
    (p_command->>'capacity')::integer,(p_command->>'amount_paise')::integer,false,(p_command->>'published')::boolean,coalesce(mentor_id,actor_id))
    on conflict(id) do update set host_id=coalesce(mentor_id,public.listings.host_id),kind=excluded.kind,title=excluded.title,description=excluded.description,
      starts_at=excluded.starts_at,capacity=excluded.capacity,amount_paise=excluded.amount_paise,
      published=excluded.published,updated_at=now();
 elsif exists(select 1 from public.listings where id=target_id) then
   raise exception 'Cannot detach session';
 end if;
 else raise exception 'Unknown operation'; end if;
 insert into public.audit_log(actor,action,target) values(actor_id,op,target_id::text);
 return '{"access":"admin","saved":true}';
end $$;
revoke all on function public.staff_console(text,text,boolean,jsonb) from public,anon,authenticated;
grant execute on function public.staff_console(text,text,boolean,jsonb) to service_role;
