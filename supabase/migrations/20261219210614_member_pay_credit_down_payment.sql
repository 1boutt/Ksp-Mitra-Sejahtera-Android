create or replace function public.member_pay_credit_down_payment(p_application_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := (select auth.uid());
  v_app public.credit_applications%rowtype;
  v_contract public.credit_contracts%rowtype;
  v_balance numeric(14,2);
  v_submission_id uuid;
  v_new_balance numeric(14,2);
begin
  if v_uid is null then
    raise exception 'Silakan masuk kembali.';
  end if;

  select * into v_app
  from public.credit_applications
  where id = p_application_id and customer_id = v_uid
  for update;

  if not found then raise exception 'Pengajuan cicilan tidak ditemukan.'; end if;
  if v_app.status <> 'approved' then raise exception 'Pengajuan belum disetujui Admin.'; end if;

  select * into v_contract
  from public.credit_contracts
  where application_id = p_application_id and customer_id = v_uid
  order by approved_at desc
  limit 1
  for update;

  if not found then raise exception 'Kontrak cicilan belum tersedia.'; end if;
  if v_contract.contract_status not in ('signed','legacy') then
    raise exception 'Setujui kontrak cicilan terlebih dahulu.';
  end if;

  if exists (
    select 1 from public.down_payment_submissions
    where application_id = p_application_id and customer_id = v_uid
      and status in ('pending_review','pending','verified')
  ) then
    raise exception 'Pembayaran uang muka untuk pengajuan ini sudah tercatat.';
  end if;

  if exists (
    select 1 from public.tipzy_payment_transactions
    where application_id = p_application_id and customer_id = v_uid
      and transaction_type = 'down_payment' and status in ('creating','pending')
  ) then
    raise exception 'Pembayaran Tipzy untuk uang muka masih berlangsung.';
  end if;

  select balance into v_balance
  from public.member_wallets
  where customer_id = v_uid
  for update;

  if not found or coalesce(v_balance,0) < v_contract.down_payment then
    raise exception 'Saldo simpanan tidak mencukupi untuk membayar uang muka.';
  end if;

  update public.member_wallets
  set balance = balance - v_contract.down_payment, updated_at = now()
  where customer_id = v_uid
  returning balance into v_new_balance;

  insert into public.down_payment_submissions(
    application_id, customer_id, payment_method, status
  ) values (
    p_application_id, v_uid, 'Saldo Simpanan', 'pending_review'
  ) returning id into v_submission_id;

  update public.down_payment_submissions
  set status = 'verified', verified_at = now()
  where id = v_submission_id;

  return jsonb_build_object(
    'ok', true,
    'submission_id', v_submission_id,
    'amount', v_contract.down_payment,
    'balance', v_new_balance
  );
end;
$function$;

revoke all on function public.member_pay_credit_down_payment(uuid) from public, anon;
grant execute on function public.member_pay_credit_down_payment(uuid) to authenticated;
