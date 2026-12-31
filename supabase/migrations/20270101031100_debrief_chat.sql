create or replace function public.coach_session(actor uuid,cmd jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 current_day date:=(now() at time zone 'Asia/Kolkata')::date;
 policy public.ops_policy; total bigint; actual int;
 q public.mentor_budget; op text:=cmd->>'op'; k text:=cmd->>'kind';
 paid boolean; allowance int; input_count bigint; ceiling int; available int; refund int;
 r jsonb; t timestamptz:=now();
begin
 insert into public.mentor_budget(member) values(actor) on conflict do nothing;
 select * into q from public.mentor_budget where member=actor for update;
 select exists(select 1 from public.subscriptions where user_id=actor and expires_at>t) into paid;
 select * into strict policy from public.ops_policy where singleton;
 allowance:=case when paid then policy.paid_session else policy.free_day end;
 ceiling:=case when paid then policy.paid_week else policy.free_week end;
 if op in ('save','cancel') then
   if q.ticket is null or q.ticket is distinct from (cmd->>'lease')::uuid or q.expires<=t
      or q.premium<>paid or (op='save' and k is distinct from q.action) then return '{"stale":true}';end if;
   refund:=q.reserved-greatest(0,least(q.reserved,coalesce((cmd->>'used')::int,q.reserved)));
   if q.reservation_day is not null then
     actual:=q.reserved-refund;
     update public.ops_usage set charged=charged-refund,
      free_tokens=free_tokens+case when paid then 0 else actual end,
      paid_tokens=paid_tokens+case when paid then actual else 0 end,
      chats=chats+(q.action='chat' and op='save')::int,
      lessons=lessons+(q.action='lesson' and op='save')::int,
      reviews=reviews+(q.action='review' and op='save')::int,
      inputs=inputs+least(1000000,greatest(0,(cmd->>'inputTokens')::int))
      where day=q.reservation_day;
   end if;
   q.spent:=greatest(0,q.spent-refund);q.weekly:=greatest(0,q.weekly-refund);q.ticket:=null;
 elsif q.expires<=t then q.ticket:=null;
 end if;
 if q.week_end<=t then q.week_end:=null;q.weekly:=0;end if;
 if q.until_at<=t or q.premium is distinct from paid then q.until_at:=null;q.spent:=0;end if;
 if q.ticket is not null and q.premium is distinct from paid then return '{"limited":true}';end if;
 available:=greatest(0,least(allowance-q.spent,ceiling-q.weekly));
 if op='begin' then
   if not paid and k is distinct from 'chat' then return '{"denied":true}';end if;
   if q.ticket is not null or available=0 then return '{"limited":true}';end if;
   perform 1 from public.ops_policy where singleton and revision=policy.revision for share;
   if not found then return '{"stale":true}'; end if;
   if not policy.ai then return '{"paused":true}';end if;
   insert into public.ops_usage(day) values(current_day) on conflict do nothing;
   select charged,inputs into total,input_count from public.ops_usage where day=current_day for update;
   -- Rates in hundredths of a USD per million tokens. In-flight output is reserved.
   -- This cutoff is an estimate because prompt usage arrives after generation.
   if policy.spend_cents>0 and input_count*14+total*40>=policy.spend_cents::bigint*1000000 then
     perform public.ops_signal('AI daily estimated spend');
     return '{"paused":true}';
   end if;
   if policy.daily_limit>0 then
     available:=least(available,policy.daily_limit-total);
     if available<=0 then
       perform public.ops_signal('AI daily output cap');
       return '{"limited":true}';
     end if;
   end if;
   q.reservation_day:=current_day;
   q.reserved:=least(available,case k when 'lesson' then 1000 when 'review' then 350 else 400 end);
   q.action:=k;q.expires:=t+interval '55 seconds';
   q.week_end:=coalesce(q.week_end,t+interval '7 days');
   q.until_at:=coalesce(q.until_at,case when paid then t+interval '8 hours' else
     ((t at time zone 'Asia/Kolkata')::date+1)::timestamp at time zone 'Asia/Kolkata' end);
   q.spent:=q.spent+q.reserved;q.weekly:=q.weekly+q.reserved;
 end if;
 -- Report coaching never depends on a career path. Retain the same premium
 -- meter, lease checks and role restrictions as ordinary mentor chat.
 if paid and not (coalesce(cmd->>'debrief','')='true' and coalesce(k,'')='chat' and op in ('begin','save')) then
   r:=public.coach_course(actor,cmd);
   if op='begin' and not (r?'lease') then return r;end if;
 else
   if op='grade' then return '{"denied":true}';end if;
   if op='save' then
     q.history:=q.history||jsonb_build_array(jsonb_build_object('ask',cmd->>'text','answer',cmd->'output'->>'answer'));
     if jsonb_array_length(q.history)>6 then q.history:=q.history-0;end if;
   end if;
   r:=jsonb_build_object('stage',0,'history',q.history);
   if op='begin' then r:=r||jsonb_build_object('lease',gen_random_uuid());end if;
 end if;
 if op='begin' then
   q.ticket:=(r->>'lease')::uuid;
   update public.ops_usage set charged=charged+q.reserved where day=current_day;
 end if;
 update public.mentor_budget set reservation_day=q.reservation_day,premium=paid,until_at=q.until_at,week_end=q.week_end,spent=q.spent,
 weekly=q.weekly,ticket=q.ticket,expires=q.expires,reserved=q.reserved,action=q.action,history=q.history where member=actor;
 if op='begin' then return r||jsonb_build_object('budget',q.reserved);end if;
 select u.charged,u.inputs into total,input_count from public.ops_usage u where day=current_day;
 total:=coalesce(total,0);
 input_count:=coalesce(input_count,0);
 return r||jsonb_build_object('freeChat',not paid,'remaining',greatest(0,least(allowance-q.spent,ceiling-q.weekly)),
 'sessionLimit',allowance,'sessionLeft',greatest(0,allowance-q.spent),'weekLeft',greatest(0,ceiling-q.weekly),'weekLimit',ceiling,
 'aiEnabled',policy.ai and (policy.daily_limit=0 or total<policy.daily_limit)
  and (policy.spend_cents=0 or input_count*14+total*40<policy.spend_cents::bigint*1000000),
 'sessionReset',q.until_at,'weekReset',q.week_end);
end $$;
