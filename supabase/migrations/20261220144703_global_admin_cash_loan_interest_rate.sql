create table if not exists public.cash_loan_settings (
  id boolean primary key default true check (id = true),
  interest_rate numeric(6,2) not null default 3.00 check (interest_rate >= 0 and interest_rate <= 100),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);
alter table public.cash_loan_settings enable row level security;
drop policy if exists "authenticated can read cash loan settings" on public.cash_loan_settings;
create policy "authenticated can read cash loan settings"
  on public.cash_loan_settings for select to authenticated using (true);
insert into public.cash_loan_settings(id,interest_rate)
values(true,3.00) on conflict(id) do nothing;

drop function if exists public.admin_set_cash_loan_interest_rate(uuid,numeric);
create or replace function public.admin_set_global_cash_loan_interest_rate(p_interest_rate numeric)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not (select private.is_admin()) then raise exception 'Akses hanya untuk Admin.'; end if;
  if p_interest_rate is null or p_interest_rate < 0 or p_interest_rate > 100 then
    raise exception 'Bunga harus antara 0 sampai 100 persen.';
  end if;
  insert into public.cash_loan_settings(id,interest_rate,updated_at,updated_by)
  values(true,round(p_interest_rate,2),now(),(select auth.uid()))
  on conflict(id) do update set interest_rate=excluded.interest_rate,updated_at=now(),updated_by=(select auth.uid());
end;
$$;
revoke all on function public.admin_set_global_cash_loan_interest_rate(numeric) from public, anon;
grant execute on function public.admin_set_global_cash_loan_interest_rate(numeric) to authenticated;

create or replace function public.apply_global_cash_loan_interest_rate()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  select s.interest_rate into new.interest_rate
  from public.cash_loan_settings s where s.id=true;
  if new.interest_rate is null then raise exception 'Pengaturan bunga pinjaman belum tersedia.'; end if;
  return new;
end;
$$;
drop trigger if exists trg_apply_global_cash_loan_interest_rate on public.cash_loan_disbursement_requests;
create trigger trg_apply_global_cash_loan_interest_rate
before insert on public.cash_loan_disbursement_requests
for each row execute function public.apply_global_cash_loan_interest_rate();

alter table public.cash_loan_disbursement_requests
  drop constraint if exists cash_loan_disbursement_requests_interest_rate_check;
alter table public.cash_loan_disbursement_requests
  add constraint cash_loan_disbursement_requests_interest_rate_check
  check (interest_rate >= 0 and interest_rate <= 100);

drop policy if exists "members request own cash loan disbursement" on public.cash_loan_disbursement_requests;
create policy "members request own cash loan disbursement"
on public.cash_loan_disbursement_requests for insert to authenticated
with check (
  customer_id = (select auth.uid())
  and status = 'requested'
  and exists (
    select 1 from public.cash_loan_applications a
    where a.id = application_id and a.customer_id = (select auth.uid()) and a.status = 'approved'
  )
  and exists (
    select 1 from public.paylater_accounts p
    where p.customer_id = (select auth.uid())
      and (p.cash_loan_limit - coalesce(p.cash_loan_used,0)) >= amount
  )
  and (
    exists (select 1 from public.member_wallet_topup_transactions t
      where t.customer_id = (select auth.uid()) and t.status = 'paid')
    or exists (select 1 from public.member_wallet_requests w
      where w.customer_id = (select auth.uid()) and w.status = 'approved' and w.request_type = 'topup')
  )
);
