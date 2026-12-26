-- Resolve the startup gate in one database trip without skipping moderation checks.
create function public.startup_access(p_uid text,p_email text,p_verified boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare who uuid; stop_at timestamptz;
begin
 select user_id into who from public.identity_map where firebase_uid=p_uid;
 if who is null then return '{"access":"member"}'; end if;
 select greatest((public.study_tools(who,'{"action":"status"}')->>'until')::timestamptz,
 (select case when removed then '9999-12-31'::timestamptz else restricted_until end
 from public.member_controls where member=who)) into stop_at;
 if stop_at>now() then return jsonb_build_object('access','suspended','until',stop_at); end if;
 return public.staff_console(p_uid,p_email,p_verified,'{"action":"access"}');
end $$;

create table public.invite_codes(
 member uuid primary key references public.profiles on delete cascade,
 code text unique not null default upper(left(replace(gen_random_uuid()::text,'-',''),12))
);
create table public.invite_rewards(
 invited uuid primary key references public.profiles on delete cascade,
 inviter uuid not null references public.profiles on delete cascade,
 awarded timestamptz not null default now(), check(inviter<>invited)
);
create index invite_rewards_inviter on public.invite_rewards(inviter);
alter table public.invite_codes enable row level security;
alter table public.invite_rewards enable row level security;
revoke all on public.invite_codes,public.invite_rewards from public,anon,authenticated;
create function public.invite_points(actor uuid, invite text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare sponsor uuid; eligible boolean; claimed boolean:=false;
begin
 insert into public.invite_codes(member) values(actor) on conflict(member) do nothing;
 select exists(select from public.profiles where id=actor and created_at>now()-interval '7 days')
 and not exists(select from public.invite_rewards where invited=actor) into eligible;
 if invite is not null and eligible and exists(select from public.challenge_wins where member=actor) then
   select c.member into sponsor from public.invite_codes c join public.profiles p on p.id=c.member
    where c.code=upper(trim(invite)) and c.member<>actor
    and p.created_at<(select created_at from public.profiles where id=actor)
    and not exists(select from public.member_controls where member=c.member and (removed or restricted_until>now()));
   if sponsor is not null then
    insert into public.invite_rewards(invited,inviter) values(actor,sponsor) on conflict do nothing;
    if found then
     insert into public.learning_awards(member,source,points) values
      (actor,'invite-joined',25),(sponsor,'invite-'||actor,25);
     claimed:=true;eligible:=false;
    end if;
   end if;
 end if;
 return jsonb_build_object('code',(select code from public.invite_codes where member=actor),
 'count',(select count(*) from public.invite_rewards where inviter=actor),'eligible',eligible,'claimed',claimed);
end $$;
revoke all on function public.startup_access(text,text,boolean),public.invite_points(uuid,text) from public,anon,authenticated;
grant execute on function public.startup_access(text,text,boolean),public.invite_points(uuid,text) to service_role;
