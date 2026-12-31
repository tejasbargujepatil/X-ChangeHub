-- One active admission per account per hour. No voice, SDP or CV storage.
create table public.audio_interview_admission (
 member uuid primary key references public.profiles on delete cascade,
 admitted_at timestamptz not null,
 ticket uuid not null
);
alter table public.audio_interview_admission enable row level security;
revoke all on public.audio_interview_admission from public,anon,authenticated,service_role;

create function public.audio_interview_admit(actor uuid, release_ticket uuid default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare token uuid;
begin
 if release_ticket is not null then
   delete from public.audio_interview_admission where member=actor and ticket=release_ticket;
   return jsonb_build_object('released',found);
 end if;
 if not exists(select from public.ops_policy where singleton and ai)
 or not exists(select from public.subscriptions where user_id=actor and expires_at>now())
 then return '{"denied":true}'; end if;
 insert into public.audio_interview_admission as a values(actor,now(),gen_random_uuid())
 on conflict(member) do update set admitted_at=now(),ticket=excluded.ticket
 where a.admitted_at<=now()-interval '1 hour' returning ticket into token;
 return jsonb_build_object('ticket',token);
end $$;
revoke all on function public.audio_interview_admit(uuid,uuid) from public,anon,authenticated;
grant execute on function public.audio_interview_admit(uuid,uuid) to service_role;
