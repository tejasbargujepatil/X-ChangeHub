create table public.campuses(
 id uuid primary key default gen_random_uuid(),
 title text not null check(length(trim(title)) between 3 and 80),
 code text unique not null default upper(substr(replace(gen_random_uuid()::text,'-',''),1,12))
);
create unique index campus_title on public.campuses(lower(trim(title)));
create table public.campus_members(
 member uuid primary key references public.profiles(id) on delete cascade,
 campus uuid not null references public.campuses(id) on delete cascade,
 joined date not null default (now() at time zone 'Asia/Kolkata')::date
);
create index campus_roster on public.campus_members(campus);
alter table public.campuses enable row level security;
alter table public.campus_members enable row level security;
revoke all on public.campuses,public.campus_members from public,anon,authenticated;
grant select,insert on public.campuses to service_role;
grant select,insert,delete on public.campus_members to service_role;

create function public.campus_league(actor uuid,op text,invite text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare today date:=(now() at time zone 'Asia/Kolkata')::date;
begin
 if op='join' then
  insert into public.campus_members(member,campus)
  select actor,id from public.campuses where code=invite
  on conflict(member) do nothing;
  if not found and not exists(select from public.campus_members where member=actor) then
   return '{"invalid":true}';
  end if;
 elsif op='leave' then
  delete from public.campus_members where member=actor;
 elsif op is distinct from 'board' then raise exception 'Unknown campus operation';
 end if;
 return (with scores as (
   select m.campus,m.member,count(distinct a.day) as days
   from public.campus_members m
   left join public.learning_awards a on a.member=m.member
    and a.day between greatest(today-6,m.joined) and today
    and (a.source in ('lesson','exchange','quiz') or a.source like 'challenge-%')
   where not exists(select from public.member_controls c where c.member=m.member
       and (c.removed or c.restricted_until>now()))
   group by m.campus,m.member
 ), ranked as (
   select c.title,sum(s.days) score from scores s join public.campuses c on c.id=s.campus
   group by c.id having count(*)>=5 order by score desc,c.title limit 20
 )
 select jsonb_build_object(
   'mine',(select c.title from public.campuses c join public.campus_members m on m.campus=c.id where m.member=actor),
   'days',coalesce((select days from scores where member=actor),0),
   'leaders',coalesce((select jsonb_agg(to_jsonb(r) order by score desc,title) from ranked r),'[]'::jsonb)
 ));
end $$;
revoke all on function public.campus_league(uuid,text,text) from public,anon,authenticated;
grant execute on function public.campus_league(uuid,text,text) to service_role;
grant select(member,day,source) on public.learning_awards to service_role;
