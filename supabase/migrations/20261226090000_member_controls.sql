alter table public.ops_policy alter column paid_session set default 5000;
update public.ops_policy set paid_session=5000,revision=revision+1 where paid_session=1000;

-- Reversible access decisions are independent of call-report suspensions.
create table public.member_controls(
 member uuid primary key references public.profiles on delete cascade,
 restricted_until timestamptz, removed boolean not null,
 check(removed=(restricted_until is null))
);
alter table public.member_controls enable row level security;
revoke all on public.member_controls from public,anon,authenticated;
grant select on public.member_controls to service_role;

create function public.staff_manage(p_uid text,p_email text,p_verified boolean,p_command jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 gate jsonb:=public.staff_console(p_uid,p_email,p_verified,'{"action":"access"}');
 actor_id uuid; target_id uuid; op text:=p_command->>'action'; duration int;
begin
 if gate->>'access' is distinct from 'admin' then return gate; end if;
 select user_id into strict actor_id from public.identity_map where firebase_uid=p_uid;
 target_id:=(p_command->>'id')::uuid;
 if op='deleteMaterial' then
   perform 1 from public.premium_materials where id=target_id for update;
   if not found then raise exception 'Missing material'; end if;
   perform 1 from public.listings where id=target_id for update;
   if found then
     if exists(select from public.bookings where listing_id=target_id)
       or exists(select from public.payments where listing_id=target_id)
       then raise exception 'Session has reservations'; end if;
     delete from public.listings where id=target_id;
   end if;
   delete from public.premium_materials where id=target_id;
 else
   perform 1 from public.profiles where id=target_id for update;
   if not found or target_id=actor_id or exists(select from public.staff_roles where user_id=target_id)
    then raise exception 'Protected member'; end if;
   if op='syncMember' then null;
   elsif op='restoreMember' then
     delete from public.member_controls where member=target_id;
   elsif op='removeMember' then
     insert into public.member_controls values(target_id,null,true)
     on conflict(member) do update set removed=true,restricted_until=null;
   elsif op='restrictMember' then
     duration:=(p_command->>'days')::int;
     if duration is null or duration not in (1,5,7,30) or exists(select from public.member_controls where member=target_id and removed)
       then raise exception 'Invalid restriction'; end if;
     insert into public.member_controls values(target_id,now()+duration*interval '1 day',false)
     on conflict(member) do update set restricted_until=greatest(member_controls.restricted_until,excluded.restricted_until);
   else raise exception 'Unknown operation'; end if;
 end if;
 insert into public.audit_log(actor,action,target) values(actor_id,op||coalesce(' '||duration::text||' days',''),target_id::text);
 return '{"access":"admin","saved":true}';
end $$;
revoke all on function public.staff_manage(text,text,boolean,jsonb) from public,anon,authenticated;
grant execute on function public.staff_manage(text,text,boolean,jsonb) to service_role;
