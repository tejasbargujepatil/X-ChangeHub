-- Aggregates only. No user identifiers, prompts, or individual request logs.
create function public.monitor_snapshot() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
 'database_bytes',pg_database_size(current_database()),
 'connections',pg_stat_get_db_numbackends((select oid from pg_database where datname=current_database())),
 'services',coalesce((select jsonb_agg(to_jsonb(s)) from (
   select service,sum(requests) requests,sum(errors) errors,sum(limited) limited,
   sum(rejected) rejected,sum(elapsed) elapsed_ms,sum(inputs) inputs,sum(outputs) outputs
   from public.ops_minute where bucket>=date_trunc('minute',now())-interval '5 minutes'
   and bucket<date_trunc('minute',now()) group by service
 ) s),'[]'::jsonb))
$$;
revoke all on function public.monitor_snapshot() from public,anon,authenticated;
grant execute on function public.monitor_snapshot() to service_role;
