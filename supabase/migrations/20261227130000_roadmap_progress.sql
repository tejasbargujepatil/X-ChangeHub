create table public.roadmap_marks(
 member uuid references public.profiles on delete cascade,
 plan_hash text check(plan_hash ~ '^[a-f0-9]{64}$'),
 marks jsonb not null default '{}',
 primary key(member,plan_hash)
);
alter table public.roadmap_marks enable row level security;
revoke all on public.roadmap_marks from public,anon,authenticated;
grant select,insert,update on public.roadmap_marks to service_role;
create function public.sync_roadmap(actor uuid,plan text,seed jsonb,patch jsonb)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare result jsonb;
begin
 if jsonb_typeof(seed) is distinct from 'object' or jsonb_typeof(patch) is distinct from 'object'
 or exists(select from jsonb_each(seed||patch) where key !~ '^[0-3]([.](read|practice|project|peer))?$' or jsonb_typeof(value)<>'boolean')
 then raise exception 'Invalid progress'; end if;
 insert into public.roadmap_marks as r values(actor,plan,seed||patch)
 on conflict(member,plan_hash) do update set marks=r.marks||patch
 returning marks into result;
 return jsonb_build_object('marks',result);
end $$;
revoke all on function public.sync_roadmap(uuid,text,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.sync_roadmap(uuid,text,jsonb,jsonb) to service_role;
