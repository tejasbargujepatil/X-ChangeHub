-- Only keep free reservations for the current quota day. No interview content.
create table public.interview_reservations(
 ticket uuid primary key default gen_random_uuid(),
 member uuid not null references public.interview_meter(member) on delete cascade,
 day date not null
);
create index interview_res_member on public.interview_reservations(member,day);
alter table public.interview_reservations enable row level security;
revoke all on public.interview_reservations from public,anon,authenticated;
create function public.reserve_interview(actor uuid,input_bytes int,advanced boolean,activate boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb; token uuid; today date:=(now() at time zone 'Asia/Kolkata')::date;
begin
 result:=public.interview_turn(actor,input_bytes,advanced,activate);
 if result->>'premium'='false' then
  delete from public.interview_reservations where member=actor and day<today;
  insert into public.interview_reservations(member,day) values(actor,today) returning ticket into token;
  result:=result||jsonb_build_object('ticket',token);
 end if;
 return result;
end $$;
create function public.release_interview(actor uuid,reservation uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare charged_day date;
begin
 perform 1 from public.interview_meter where member=actor for update;
 delete from public.interview_reservations where ticket=reservation and member=actor returning day into charged_day;
 update public.interview_meter set used=used-200 where member=actor and day=charged_day and used>=200;
 return jsonb_build_object('released',found);
end $$;
revoke all on function public.reserve_interview(uuid,int,boolean,boolean),public.release_interview(uuid,uuid) from public,anon,authenticated;
grant execute on function public.reserve_interview(uuid,int,boolean,boolean),public.release_interview(uuid,uuid) to service_role;
