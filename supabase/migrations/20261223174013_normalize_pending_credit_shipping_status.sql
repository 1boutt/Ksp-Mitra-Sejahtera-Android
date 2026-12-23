update public.credit_applications
set shipping_status = case
  when status = 'rejected' then 'Batal'
  else 'Menunggu Konfirmasi'
end
where status in ('submitted', 'reviewing', 'rejected');
