-- Cash loan applications request an Admin-assigned limit first.
-- The application step must not require an existing loan limit or reserve funds.
create or replace function private.validate_cash_loan_application()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if (select auth.uid()) is null or new.customer_id <> (select auth.uid()) then
    raise exception 'Pengajuan hanya dapat dibuat untuk akun anggota yang sedang masuk';
  end if;
  if new.status <> 'submitted' then
    raise exception 'Status awal pengajuan harus submitted';
  end if;
  if coalesce(new.monthly_salary,0) <= 0
     or coalesce(new.salary_slip_path,'') = ''
     or split_part(new.salary_slip_path,'/',1) <> new.customer_id::text
     or coalesce(new.company_name,'') = ''
     or coalesce(new.company_street,'') = ''
     or coalesce(new.company_rt_rw,'') = ''
     or coalesce(new.company_kelurahan,'') = ''
     or coalesce(new.company_kecamatan,'') = ''
     or coalesce(new.company_city,'') = ''
     or coalesce(new.company_postal_code,'') = '' then
    raise exception 'Data pengajuan dan foto slip gaji wajib dilengkapi';
  end if;
  new.requested_amount := null;
  new.tenor_months := null;
  return new;
end;
$function$;

-- Admin approval assigns the limit; it does not consume it.
create or replace function private.reserve_cash_loan_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if old.status in ('submitted','reviewing') and new.status in ('approved','rejected') then
    if not (select private.is_admin()) then
      raise exception 'Only admin can review cash loan applications';
    end if;
    new.reviewed_by := (select auth.uid());
    new.reviewed_at := now();
  end if;
  return new;
end;
$function$;
