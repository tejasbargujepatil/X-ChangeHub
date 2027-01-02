-- Existing staff-only RPC. No new tracking or client grants.
create index if not exists learning_awards_recent on public.learning_awards(day,member);
create index if not exists prepaid_first_by_member on public.prepaid_receipts(user_id,created_at);
create or replace function public.prepaid_summary() returns jsonb
language sql stable security invoker set search_path='' as $$
 with calendar as (select (now() at time zone 'Asia/Kolkata')::date today),
 learners as (
   select member, min(day) first_day,
     bool_or(day>=today-6) active, bool_or(day between today-13 and today-7) prior
   from public.learning_awards cross join calendar
   where day between today-29 and today
     and (source in ('lesson','exchange','quiz') or source like 'challenge-%')
   group by member
 ), cohort as (
   select l.*, (select min(created_at) from public.prepaid_receipts
     where user_id=l.member and created_at<=now()) first_paid
   from learners l
 ), eligible as (
   select *, (first_day::timestamp at time zone 'Asia/Kolkata') start_time from cohort
 )
 select (select jsonb_build_object(
   'play',count(*) filter(where provider='play'),
   'web',count(*) filter(where provider='razorpay'),
   'members',count(distinct user_id)
 ) from public.prepaid_receipts where created_at between now()-interval '30 days' and now())
 || jsonb_build_object(
   'weekly',count(*) filter(where active),
   'previous',count(*) filter(where prior),
   'returning',count(*) filter(where active and prior),
   'eligible',count(*) filter(where first_paid is null or first_paid>=start_time),
   'converted',count(*) filter(where first_paid>=start_time)
 ) from eligible
$$;
revoke all on function public.prepaid_summary() from public,anon,authenticated;
grant execute on function public.prepaid_summary() to service_role;
