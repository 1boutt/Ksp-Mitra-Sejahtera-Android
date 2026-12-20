-- Admin can set the flat interest rate for each pending cash-loan disbursement.
create or replace function public.admin_set_cash_loan_interest_rate(
  p_request_id uuid,
  p_interest_rate numeric
)
returns void
language plpgsql
security invoker
set search_path=''
as $function$
begin
  if not (select private.is_admin()) then
    raise exception 'Akses hanya untuk Admin.';
  end if;
  if p_interest_rate is null or p_interest_rate < 0 or p_interest_rate > 100 then
    raise exception 'Bunga harus antara 0 sampai 100 persen.';
  end if;

  update public.cash_loan_disbursement_requests
     set interest_rate = round(p_interest_rate, 2)
   where id = p_request_id
     and status = 'requested';

  if not found then
    raise exception 'Permintaan pencairan tidak ditemukan atau sudah diproses.';
  end if;
end;
$function$;

revoke all on function public.admin_set_cash_loan_interest_rate(uuid,numeric) from public, anon;
grant execute on function public.admin_set_cash_loan_interest_rate(uuid,numeric) to authenticated;
