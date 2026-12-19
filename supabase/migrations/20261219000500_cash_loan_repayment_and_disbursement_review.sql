alter table public.cash_loan_disbursement_requests add column if not exists transaction_number text;

create table if not exists public.cash_loan_installments (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.cash_loan_disbursement_requests(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  installment_no integer not null check (installment_no > 0),
  due_date date not null,
  amount numeric(14,2) not null check (amount > 0),
  status text not null default 'pending' check (status in ('pending','paid')),
  paid_at timestamptz,
  transaction_number text,
  created_at timestamptz not null default now(),
  unique(request_id,installment_no)
);
alter table public.cash_loan_installments enable row level security;
drop policy if exists cash_loan_installments_read_own_or_admin on public.cash_loan_installments;
create policy cash_loan_installments_read_own_or_admin on public.cash_loan_installments
for select to authenticated using (customer_id=(select auth.uid()) or (select private.is_admin()));
revoke insert,update,delete on public.cash_loan_installments from anon,authenticated;
grant select on public.cash_loan_installments to authenticated;

create or replace function public.admin_review_cash_loan_application(p_application_id uuid,p_status text,p_admin_note text default '',p_limit numeric default null)
returns void language plpgsql set search_path=''
as $function$
declare v_customer_id uuid;
begin
  if not (select private.is_admin()) then raise exception 'Akses hanya untuk Admin.'; end if;
  if p_status not in ('reviewing','approved','rejected') then raise exception 'Status pengajuan tidak valid.'; end if;
  if p_status='approved' and coalesce(p_limit,0)<=0 then raise exception 'Limit pinjaman wajib diisi lebih dari nol.'; end if;
  update public.cash_loan_applications
     set status=p_status,admin_note=coalesce(p_admin_note,''),reviewed_by=(select auth.uid()),reviewed_at=now(),
         requested_amount=case when p_status='approved' then p_limit else requested_amount end
   where id=p_application_id and status in ('submitted','reviewing')
   returning customer_id into v_customer_id;
  if v_customer_id is null then raise exception 'Pengajuan tidak ditemukan atau sudah diproses.'; end if;
  if p_status='approved' then
    insert into public.paylater_accounts(customer_id,cash_loan_limit,assigned_by,assigned_at,updated_at,source)
    values(v_customer_id,p_limit,(select auth.uid()),now(),now(),'admin_assigned')
    on conflict(customer_id) do update set cash_loan_limit=excluded.cash_loan_limit,assigned_by=excluded.assigned_by,assigned_at=excluded.assigned_at,updated_at=excluded.updated_at,source=excluded.source;
  end if;
end;
$function$;

create or replace function public.admin_reject_cash_loan_disbursement(p_request_id uuid,p_admin_note text default '')
returns void language plpgsql security definer set search_path=''
as $function$
begin
  if not (select private.is_admin()) then raise exception 'Akses hanya untuk Admin.'; end if;
  update public.cash_loan_disbursement_requests
     set status='rejected',admin_note=coalesce(p_admin_note,''),reviewed_by=(select auth.uid()),reviewed_at=now()
   where id=p_request_id and status='requested';
  if not found then raise exception 'Permintaan pencairan tidak ditemukan atau sudah diproses.'; end if;
end;
$function$;
revoke all on function public.admin_reject_cash_loan_disbursement(uuid,text) from public,anon;
grant execute on function public.admin_reject_cash_loan_disbursement(uuid,text) to authenticated;

create or replace function public.admin_confirm_cash_loan_disbursement(p_request_id uuid)
returns void language plpgsql security definer set search_path=''
as $function$
declare v_customer_id uuid; v_amount numeric; v_limit numeric; v_used numeric;
        v_tenor integer; v_rate numeric; v_start date; v_total numeric; v_regular numeric; v_due numeric; i integer; v_tx text;
begin
  if not (select private.is_admin()) then raise exception 'Akses hanya untuk Admin.'; end if;
  select customer_id,amount,tenor_months,interest_rate into v_customer_id,v_amount,v_tenor,v_rate
    from public.cash_loan_disbursement_requests where id=p_request_id and status='requested' for update;
  if v_customer_id is null then raise exception 'Permintaan pencairan tidak ditemukan atau sudah diproses.'; end if;
  select cash_loan_limit,cash_loan_used into v_limit,v_used from public.paylater_accounts where customer_id=v_customer_id for update;
  if not found or v_amount<=0 or v_amount>coalesce(v_limit,0)-coalesce(v_used,0) then raise exception 'Nominal pencairan melebihi sisa limit anggota.'; end if;
  update public.paylater_accounts set cash_loan_used=coalesce(v_used,0)+v_amount,updated_at=now() where customer_id=v_customer_id;
  v_tx:='KSP-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
  v_start:=current_date;
  update public.cash_loan_disbursement_requests set status='disbursed',disbursed_at=now(),reviewed_by=(select auth.uid()),reviewed_at=now(),transaction_number=v_tx
   where id=p_request_id and status='requested';
  v_total:=round(v_amount*(1+(coalesce(v_rate,0)/100)),2);
  v_regular:=round(v_total/v_tenor,2);
  for i in 1..v_tenor loop
    v_due:=case when i=v_tenor then v_total-(v_regular*(v_tenor-1)) else v_regular end;
    insert into public.cash_loan_installments(request_id,customer_id,installment_no,due_date,amount)
    values(p_request_id,v_customer_id,i,(v_start+make_interval(months=>i))::date,v_due)
    on conflict(request_id,installment_no) do nothing;
  end loop;
end;
$function$;
revoke all on function public.admin_confirm_cash_loan_disbursement(uuid) from public,anon;
grant execute on function public.admin_confirm_cash_loan_disbursement(uuid) to authenticated;

create or replace function public.member_pay_cash_loan_installment(p_installment_id uuid)
returns void language plpgsql security definer set search_path=''
as $function$
declare v_customer uuid; v_amount numeric; v_status text; v_balance numeric; v_number text;
begin
  if (select auth.uid()) is null then raise exception 'Silakan masuk kembali.'; end if;
  select customer_id,amount,status into v_customer,v_amount,v_status
    from public.cash_loan_installments where id=p_installment_id for update;
  if v_customer is null or v_customer<>(select auth.uid()) then raise exception 'Angsuran tidak ditemukan.'; end if;
  if v_status<>'pending' then raise exception 'Angsuran ini sudah dibayar.'; end if;
  select balance into v_balance from public.member_wallets where customer_id=v_customer for update;
  if not found or coalesce(v_balance,0)<v_amount then raise exception 'Saldo simpanan tidak mencukupi untuk membayar angsuran.'; end if;
  update public.member_wallets set balance=balance-v_amount,updated_at=now() where customer_id=v_customer;
  v_number:='KSP-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
  update public.cash_loan_installments set status='paid',paid_at=now(),transaction_number=v_number where id=p_installment_id and status='pending';
  if not found then raise exception 'Angsuran sudah diproses.'; end if;
end;
$function$;
revoke all on function public.member_pay_cash_loan_installment(uuid) from public,anon;
grant execute on function public.member_pay_cash_loan_installment(uuid) to authenticated;
