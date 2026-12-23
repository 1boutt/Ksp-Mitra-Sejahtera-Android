-- Store a stable seven-digit reference for approved savings withdrawals.
alter table public.member_wallet_requests
  add column if not exists transaction_number text;

create unique index if not exists member_wallet_requests_transaction_number_uidx
  on public.member_wallet_requests (transaction_number)
  where transaction_number is not null;

-- Backfill approved withdrawals that predate the transaction number field.
do $$
declare
  r record;
  v_number text;
begin
  for r in
    select id
    from public.member_wallet_requests
    where request_type = 'withdrawal'
      and status = 'approved'
      and (transaction_number is null or btrim(transaction_number) = '')
  loop
    loop
      v_number := (1000000 + floor(random() * 9000000))::bigint::text;
      exit when not exists (
        select 1 from public.member_wallet_requests
        where transaction_number = v_number
      );
    end loop;
    update public.member_wallet_requests
    set transaction_number = v_number
    where id = r.id;
  end loop;
end;
$$;
