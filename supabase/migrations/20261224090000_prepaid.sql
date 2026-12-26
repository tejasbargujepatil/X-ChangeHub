create table public.prepaid_orders (
 id text primary key, user_id uuid not null references public.profiles on delete cascade,
 created_at timestamptz not null default now()
);
create table public.prepaid_receipts (
 id text primary key, user_id uuid references public.profiles on delete set null,
 provider text not null check(provider in ('play','razorpay')),
 created_at timestamptz not null default now()
);
alter table public.prepaid_orders enable row level security;
alter table public.prepaid_receipts enable row level security;
revoke all on public.prepaid_orders, public.prepaid_receipts from public,anon,authenticated;
grant select,insert on public.prepaid_orders,public.prepaid_receipts to service_role;

-- Only called after provider verification. Keep a tombstone on account deletion.
create function public.apply_prepaid(actor uuid, channel text, receipt text)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 if actor is null or length(receipt) < 8 then return false; end if;
 if channel='razorpay' and not exists(select from public.prepaid_orders where id=receipt and user_id=actor)
 then return false; end if;
 insert into public.prepaid_receipts(id,user_id,provider) values(receipt,actor,channel)
 on conflict do nothing;
 if not found then
   return exists(select from public.prepaid_receipts where id=receipt and user_id=actor and provider=channel);
 end if;
 insert into public.subscriptions as s(user_id,expires_at) values(actor,now()+interval '30 days')
 on conflict(user_id) do update set expires_at=greatest(now(),s.expires_at)+interval '30 days';
 return true;
end $$;
revoke all on function public.apply_prepaid(uuid,text,text) from public,anon,authenticated;
grant execute on function public.apply_prepaid(uuid,text,text) to service_role;
