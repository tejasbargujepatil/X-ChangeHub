-- Gross estimates at current list price only. No payment tokens or member IDs.
create index prepaid_receipts_time_provider on public.prepaid_receipts(created_at,provider);
create function public.prepaid_summary() returns jsonb
language sql stable security invoker set search_path='' as $$
 select jsonb_build_object(
   'play',count(*) filter(where provider='play'),
   'web',count(*) filter(where provider='razorpay'),
   'members',count(distinct user_id)
 ) from public.prepaid_receipts
 where created_at >= now()-interval '30 days' and created_at <= now()
$$;
revoke all on function public.prepaid_summary() from public,anon,authenticated;
grant execute on function public.prepaid_summary() to service_role;
