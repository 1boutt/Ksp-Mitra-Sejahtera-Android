-- Allow every shipping milestone used by the Admin tracking workflow.
alter table public.credit_applications
  drop constraint if exists credit_applications_shipping_status_check;

alter table public.credit_applications
  add constraint credit_applications_shipping_status_check
  check (
    shipping_status = any (
      array[
        'Di proses'::text,
        'Di kirim'::text,
        'Sedang Transit'::text,
        'Kurir Di tugaskan'::text,
        'Telah sampai tujuan'::text
      ]
    )
  );
