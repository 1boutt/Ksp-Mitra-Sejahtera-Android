-- Prevent direct RPC access to internal trigger and customer-cancellation functions.
REVOKE EXECUTE ON FUNCTION public.customer_cancel_unpaid_credit_application(uuid) FROM anon;
REVOKE EXECUTE ON FUNCTION public.touch_chat_conversation() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.touch_chat_conversation() TO service_role;
