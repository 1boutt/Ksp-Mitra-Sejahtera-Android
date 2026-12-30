alter table public.member_wallet_topup_transactions
  add column if not exists mitepay_reference text,
  add column if not exists mitepay_merchant_reference text;
alter table public.tipzy_payment_transactions
  add column if not exists mitepay_reference text,
  add column if not exists mitepay_merchant_reference text;
alter table public.ewallet_topup_orders
  add column if not exists mitepay_reference text,
  add column if not exists mitepay_merchant_reference text;
alter table public.cash_purchase_payment_transactions
  add column if not exists mitepay_reference text,
  add column if not exists mitepay_merchant_reference text;
create unique index if not exists member_wallet_topup_mitepay_reference_uidx on public.member_wallet_topup_transactions(mitepay_reference) where mitepay_reference is not null;
create unique index if not exists tipzy_payment_mitepay_reference_uidx on public.tipzy_payment_transactions(mitepay_reference) where mitepay_reference is not null;
create unique index if not exists ewallet_topup_mitepay_reference_uidx on public.ewallet_topup_orders(mitepay_reference) where mitepay_reference is not null;
create unique index if not exists cash_purchase_payment_mitepay_reference_uidx on public.cash_purchase_payment_transactions(mitepay_reference) where mitepay_reference is not null;
create unique index if not exists cash_purchase_payment_mitepay_merchant_reference_uidx on public.cash_purchase_payment_transactions(mitepay_merchant_reference) where mitepay_merchant_reference is not null;
create or replace function public.complete_cash_purchase_tipzy_payment(p_transaction_id uuid,p_paid_at timestamptz,p_paid_amount numeric)
returns void language plpgsql security definer set search_path to '' as $function$
declare v_tx public.cash_purchase_payment_transactions%rowtype; v_order public.cash_purchase_orders%rowtype;
begin
 select * into v_tx from public.cash_purchase_payment_transactions where id=p_transaction_id for update;
 if not found then raise exception 'Cash purchase payment transaction not found'; end if;
 if v_tx.currency<>'IDR' or round(v_tx.amount,2)<>round(p_paid_amount,2) then raise exception 'Cash purchase payment amount or currency mismatch'; end if;
 if v_tx.status='paid' then return; end if;
 if v_tx.status not in ('pending','creating') then raise exception 'Cash purchase payment transaction is not payable'; end if;
 select * into v_order from public.cash_purchase_orders where id=v_tx.cash_order_id for update;
 if not found or v_order.customer_id<>v_tx.customer_id then raise exception 'Cash purchase order not found'; end if;
 if v_order.purchase_type='paylater' and (v_order.payment_status='cancelled' or v_order.paylater_limit_released=true) then raise exception 'Pesanan PayLater sudah dibatalkan; pembayaran ini tidak dapat diterapkan ke pesanan tersebut'; end if;
 if v_order.purchase_type='paylater' and round(v_order.down_payment_amount,2)<>round(p_paid_amount,2) then raise exception 'PayLater down payment amount mismatch'; end if;
 update public.cash_purchase_payment_transactions set status='paid',paid_at=coalesce(p_paid_at,now()),updated_at=now() where id=p_transaction_id;
 if v_order.purchase_type='paylater' then
  update public.cash_purchase_orders set payment_status='dp_paid',payment_method=v_tx.payment_channel,payment_reference=coalesce(v_tx.mitepay_reference,v_tx.tipzy_transaction_id),paid_at=coalesce(p_paid_at,now()),shipping_status='Menunggu diproses merchant',updated_at=now() where id=v_order.id and customer_id=v_tx.customer_id;
 else
  update public.cash_purchase_orders set payment_status='paid',payment_method=v_tx.payment_channel,payment_reference=coalesce(v_tx.mitepay_reference,v_tx.tipzy_transaction_id),paid_at=coalesce(p_paid_at,now()),updated_at=now() where id=v_order.id and customer_id=v_tx.customer_id;
 end if;
end;
$function$;