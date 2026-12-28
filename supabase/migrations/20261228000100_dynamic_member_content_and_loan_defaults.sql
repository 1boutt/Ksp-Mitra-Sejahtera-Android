
create table if not exists public.app_content_banners (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  detail text not null default '',
  image_url text not null default '',
  target_url text not null default '',
  is_active boolean not null default true,
  sort_order integer not null default 0,
  start_at timestamptz,
  end_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint app_content_banners_title_length check (char_length(btrim(title)) between 1 and 120),
  constraint app_content_banners_detail_length check (char_length(detail) <= 600)
);
alter table public.app_content_banners enable row level security;
grant select, insert, update, delete on public.app_content_banners to authenticated;
drop policy if exists "members read active app banners" on public.app_content_banners;
create policy "members read active app banners" on public.app_content_banners
for select to authenticated
using (
  private.is_admin()
  or (is_active and (start_at is null or start_at <= now()) and (end_at is null or end_at > now()))
);
drop policy if exists "admins manage app banners" on public.app_content_banners;
create policy "admins manage app banners" on public.app_content_banners
for all to authenticated
using (private.is_admin())
with check (private.is_admin());

create table if not exists public.member_service_transactions (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id) on delete cascade,
  service_type text not null check (service_type in ('pulsa','data','token','deposito','telkom')),
  amount numeric(14,2) not null check (amount > 0),
  status text not null default 'pending' check (status in ('pending','successful','failed','cancelled')),
  external_reference text,
  created_at timestamptz not null default now(),
  completed_at timestamptz
);
create index if not exists member_service_transactions_eligibility_idx
on public.member_service_transactions(customer_id, service_type, status, amount);
alter table public.member_service_transactions enable row level security;
grant select, insert, update on public.member_service_transactions to authenticated;
drop policy if exists "members read own service transactions" on public.member_service_transactions;
create policy "members read own service transactions" on public.member_service_transactions
for select to authenticated using (customer_id = (select auth.uid()) or private.is_admin());
drop policy if exists "admins manage member service transactions" on public.member_service_transactions;
create policy "admins manage member service transactions" on public.member_service_transactions
for all to authenticated using (private.is_admin()) with check (private.is_admin());

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_referral text;
begin
  v_referral := upper(btrim(coalesce(new.raw_user_meta_data->>'referral_code', '')));
  if v_referral = '' then
    raise exception 'Kode marketing wajib diisi.';
  end if;

  update public.marketing_referral_codes
  set used_count = used_count + 1
  where upper(code) = v_referral
    and is_active = true
    and used_count < application_limit
  returning code into v_referral;

  if not found then
    raise exception 'Kode marketing tidak valid atau kuota pengajuan telah habis.';
  end if;

  insert into public.profiles(id, full_name, phone, role, referred_by_code)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    coalesce(new.raw_user_meta_data->>'phone', ''),
    'customer',
    v_referral
  )
  on conflict(id) do nothing;

  insert into public.paylater_accounts(customer_id, cash_loan_limit, cash_loan_used, status, source, assigned_at, updated_at)
  values (new.id, 5000000, 0, 'active', 'admin_assigned', now(), now())
  on conflict(customer_id) do nothing;

  return new;
end;
$function$;

insert into public.paylater_accounts(customer_id,cash_loan_limit,cash_loan_used,status,source,assigned_at,updated_at)
select p.id,5000000,0,'active','admin_assigned',now(),now()
from public.profiles p
where p.role='customer'
  and not exists(select 1 from public.paylater_accounts a where a.customer_id=p.id)
on conflict(customer_id) do nothing;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='app_content_banners') then
      alter publication supabase_realtime add table public.app_content_banners;
    end if;
  end if;
end $$;

create index if not exists app_content_banners_created_by_idx on public.app_content_banners(created_by);
