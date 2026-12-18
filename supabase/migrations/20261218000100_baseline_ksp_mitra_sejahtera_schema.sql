CREATE SCHEMA IF NOT EXISTS private;

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

GRANT USAGE ON SCHEMA private TO authenticated, service_role;

CREATE TYPE public."app_role" AS ENUM ('customer', 'admin');

CREATE TYPE public."application_status" AS ENUM ('submitted', 'reviewing', 'approved', 'rejected', 'cancelled');

CREATE TYPE public."payment_status" AS ENUM ('pending', 'verified', 'rejected');

CREATE TABLE public.account_suspensions (user_id uuid NOT NULL, reason text NOT NULL, created_by uuid, created_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.cash_purchase_orders (id uuid DEFAULT gen_random_uuid() NOT NULL, order_number text NOT NULL, customer_id uuid NOT NULL, product_id uuid NOT NULL, product_brand text NOT NULL, product_model text NOT NULL, unit_price numeric(14,2) NOT NULL, recipient_name text NOT NULL, recipient_phone text NOT NULL, shipping_street text NOT NULL, shipping_rt_rw text NOT NULL, shipping_kelurahan text NOT NULL, shipping_kecamatan text NOT NULL, shipping_city text NOT NULL, shipping_postal_code text NOT NULL, shipping_method text NOT NULL, shipping_insurance boolean DEFAULT false NOT NULL, shipping_status text DEFAULT 'Di proses'::text NOT NULL, payment_status text DEFAULT 'unpaid'::text NOT NULL, payment_method text, payment_reference text, paid_at timestamp with time zone, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL, pickup_store_name text, pickup_store_address text, pickup_store_latitude double precision, pickup_store_longitude double precision, pickup_store_distance_km numeric(7,2), pickup_store_source text, product_variant_id uuid, product_variant_snapshot jsonb DEFAULT '{}'::jsonb NOT NULL, merchant_name text DEFAULT 'MyPay'::text NOT NULL, purchase_type text DEFAULT 'cash'::text NOT NULL, down_payment_amount numeric DEFAULT 0 NOT NULL, tenor_months integer, financed_amount numeric DEFAULT 0 NOT NULL, monthly_installment numeric DEFAULT 0 NOT NULL, limit_reserved_amount numeric DEFAULT 0 NOT NULL, paylater_limit_released boolean DEFAULT false NOT NULL);

CREATE TABLE public.cash_purchase_payment_transactions (id uuid DEFAULT gen_random_uuid() NOT NULL, cash_order_id uuid NOT NULL, customer_id uuid NOT NULL, tipzy_transaction_id text, payment_channel text NOT NULL, amount numeric(14,2) NOT NULL, currency text DEFAULT 'IDR'::text NOT NULL, status text DEFAULT 'creating'::text NOT NULL, payment_url text, payment_checkout_url text, qr_string text, virtual_account_number text, payment_code text, payment_instructions jsonb DEFAULT '{}'::jsonb NOT NULL, expires_at timestamp with time zone, paid_at timestamp with time zone, last_webhook_at timestamp with time zone, last_webhook_payload jsonb, failure_reason text, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.chat_conversations (id uuid DEFAULT gen_random_uuid() NOT NULL, customer_id uuid NOT NULL, status text DEFAULT 'open'::text NOT NULL, last_message text, last_message_at timestamp with time zone DEFAULT now() NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.chat_messages (id uuid DEFAULT gen_random_uuid() NOT NULL, conversation_id uuid NOT NULL, sender_id uuid DEFAULT auth.uid() NOT NULL, sender_role text NOT NULL, message text NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.credit_applications (id uuid DEFAULT gen_random_uuid() NOT NULL, customer_id uuid NOT NULL, product_id uuid NOT NULL, tenor_months integer NOT NULL, proposed_down_payment numeric(14,2) NOT NULL, status application_status DEFAULT 'submitted'::application_status NOT NULL, customer_note text DEFAULT ''::text NOT NULL, admin_note text DEFAULT ''::text NOT NULL, reviewed_by uuid, reviewed_at timestamp with time zone, created_at timestamp with time zone DEFAULT now() NOT NULL, residential_address text DEFAULT ''::text NOT NULL, occupation text DEFAULT ''::text NOT NULL, monthly_salary numeric DEFAULT 0 NOT NULL, emergency_contact_name text DEFAULT ''::text NOT NULL, emergency_contact_phone text DEFAULT ''::text NOT NULL, shipping_street text DEFAULT ''::text NOT NULL, shipping_house_number text DEFAULT ''::text NOT NULL, shipping_rt_rw text DEFAULT ''::text NOT NULL, shipping_kelurahan text DEFAULT ''::text NOT NULL, shipping_kecamatan text DEFAULT ''::text NOT NULL, shipping_city text DEFAULT ''::text NOT NULL, shipping_postal_code text DEFAULT ''::text NOT NULL, terms_accepted boolean DEFAULT false NOT NULL, shipping_method text DEFAULT 'JNE (Reguler)'::text NOT NULL, shipping_status text DEFAULT 'Di proses'::text NOT NULL, shipping_insurance boolean DEFAULT false NOT NULL, order_number text NOT NULL, is_archived boolean DEFAULT false NOT NULL, payment_method_id uuid, cancellation_source text, product_variant_id uuid, product_variant_snapshot jsonb DEFAULT '{}'::jsonb NOT NULL, product_price_snapshot numeric, pickup_store_name text, pickup_store_address text, pickup_store_latitude double precision, pickup_store_longitude double precision, pickup_store_distance_km numeric, pickup_store_source text, merchant_name text DEFAULT 'MyPay'::text NOT NULL);

CREATE TABLE public.credit_contracts (id uuid DEFAULT gen_random_uuid() NOT NULL, application_id uuid NOT NULL, customer_id uuid NOT NULL, product_id uuid NOT NULL, cash_price numeric(14,2) NOT NULL, down_payment numeric(14,2) NOT NULL, principal_after_dp numeric(14,2) NOT NULL, monthly_flat_interest numeric(7,4) NOT NULL, tenor_months integer NOT NULL, total_interest numeric(14,2) NOT NULL, total_payable numeric(14,2) NOT NULL, monthly_installment numeric(14,2) NOT NULL, approved_at timestamp with time zone DEFAULT now() NOT NULL, contract_status text DEFAULT 'pending_signature'::text NOT NULL, signed_name text, accepted_at timestamp with time zone, accepted_by uuid, terms_snapshot jsonb);

CREATE TABLE public.customer_addresses (id uuid DEFAULT gen_random_uuid() NOT NULL, customer_id uuid NOT NULL, street text NOT NULL, rt_rw text NOT NULL, kelurahan text NOT NULL, kecamatan text NOT NULL, city text NOT NULL, postal_code text NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.customer_notifications (id uuid DEFAULT gen_random_uuid() NOT NULL, customer_id uuid NOT NULL, application_id uuid, title text NOT NULL, message text NOT NULL, notification_type text DEFAULT 'info'::text NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL, read_at timestamp with time zone);

CREATE TABLE public.customer_verifications (id uuid DEFAULT gen_random_uuid() NOT NULL, customer_id uuid NOT NULL, full_name text NOT NULL, phone text NOT NULL, residential_address text NOT NULL, occupation text NOT NULL, monthly_salary numeric NOT NULL, emergency_contact_name text NOT NULL, emergency_contact_phone text NOT NULL, ktp_path text NOT NULL, family_card_path text NOT NULL, salary_slip_path text NOT NULL, status text DEFAULT 'pending'::text NOT NULL, admin_note text DEFAULT ''::text NOT NULL, reviewed_by uuid, reviewed_at timestamp with time zone, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL, company_name text DEFAULT ''::text NOT NULL, company_address text DEFAULT ''::text NOT NULL, company_street text DEFAULT ''::text NOT NULL, company_rt_rw text DEFAULT ''::text NOT NULL, company_kelurahan text DEFAULT ''::text NOT NULL, company_kecamatan text DEFAULT ''::text NOT NULL, company_city text DEFAULT ''::text NOT NULL, company_postal_code text DEFAULT ''::text NOT NULL, selfie_path text);

CREATE TABLE public.dana_payment_transactions (id uuid DEFAULT gen_random_uuid() NOT NULL, customer_id uuid NOT NULL, application_id uuid NOT NULL, transaction_type text NOT NULL, down_payment_submission_id uuid, installment_id uuid, merchant_order_id text NOT NULL, dana_transaction_id text, payment_channel text, amount numeric(14,2) NOT NULL, currency text DEFAULT 'IDR'::text NOT NULL, status text DEFAULT 'creating'::text NOT NULL, payment_code text, payment_url text, payment_instructions jsonb DEFAULT '{}'::jsonb NOT NULL, expires_at timestamp with time zone, paid_at timestamp with time zone, last_webhook_at timestamp with time zone, failure_reason text, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL, last_webhook_payload jsonb);

CREATE TABLE public.device_push_tokens (token text NOT NULL, user_id uuid NOT NULL, platform text DEFAULT 'android'::text NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.doku_payment_transactions (id uuid DEFAULT gen_random_uuid() NOT NULL, customer_id uuid NOT NULL, application_id uuid NOT NULL, transaction_type text NOT NULL, down_payment_submission_id uuid, installment_id uuid, merchant_order_id text NOT NULL, doku_transaction_id text, payment_channel text, amount numeric(14,2) NOT NULL, currency text DEFAULT 'IDR'::text NOT NULL, status text DEFAULT 'creating'::text NOT NULL, payment_code text, payment_url text, payment_instructions jsonb DEFAULT '{}'::jsonb NOT NULL, expires_at timestamp with time zone, paid_at timestamp with time zone, last_webhook_at timestamp with time zone, failure_reason text, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.doku_webhook_events (id uuid DEFAULT gen_random_uuid() NOT NULL, event_key text NOT NULL, merchant_order_id text, doku_transaction_id text, event_status text, received_at timestamp with time zone DEFAULT now() NOT NULL, processed_at timestamp with time zone, processing_error text);

CREATE TABLE public.down_payment_submissions (id uuid DEFAULT gen_random_uuid() NOT NULL, application_id uuid NOT NULL, customer_id uuid NOT NULL, payment_method text NOT NULL, status text DEFAULT 'pending_review'::text NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL, verified_by uuid, verified_at timestamp with time zone, is_archived boolean DEFAULT false NOT NULL);

CREATE TABLE public.fintar_gateway_transactions (id uuid DEFAULT gen_random_uuid() NOT NULL, customer_id uuid NOT NULL, application_id uuid NOT NULL, installment_id uuid, down_payment_submission_id uuid, payment_id uuid, payment_type text NOT NULL, external_id text NOT NULL, fintar_transaction_id text, checkout_url text, amount numeric(14,2) NOT NULL, status text DEFAULT 'creating'::text NOT NULL, event_id text, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL, paid_at timestamp with time zone);

CREATE TABLE public.installments (id uuid DEFAULT gen_random_uuid() NOT NULL, contract_id uuid NOT NULL, installment_number integer NOT NULL, due_date date NOT NULL, amount_due numeric(14,2) NOT NULL, amount_paid numeric(14,2) DEFAULT 0 NOT NULL, paid_at timestamp with time zone);

CREATE TABLE public.marketing_referral_codes (id uuid DEFAULT gen_random_uuid() NOT NULL, code text NOT NULL, is_active boolean DEFAULT true NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL, application_limit integer DEFAULT 500 NOT NULL, used_count integer DEFAULT 0 NOT NULL);

CREATE TABLE public.merchant_stores (id uuid DEFAULT gen_random_uuid() NOT NULL, merchant_name text NOT NULL, branch_name text NOT NULL, full_address text NOT NULL, village text, district text, city_regency text, province text, postal_code text, latitude double precision, longitude double precision, source_url text NOT NULL, address_status text DEFAULT 'address_listed'::text NOT NULL, is_active boolean DEFAULT true NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.mutasiku_payment_transactions (id uuid DEFAULT gen_random_uuid() NOT NULL, customer_id uuid NOT NULL, application_id uuid NOT NULL, transaction_type text NOT NULL, down_payment_submission_id uuid, installment_id uuid, merchant_order_id text NOT NULL, mutasiku_payment_id text, amount numeric(14,2) NOT NULL, status text DEFAULT 'pending'::text NOT NULL, payment_url text, payment_instructions jsonb DEFAULT '{}'::jsonb NOT NULL, expires_at timestamp with time zone, paid_at timestamp with time zone, last_webhook_at timestamp with time zone, last_webhook_payload jsonb, failure_reason text, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL, base_amount numeric(14,2) NOT NULL);

CREATE TABLE public.paylater_accounts (customer_id uuid NOT NULL, credit_limit numeric(14,2) DEFAULT 0 NOT NULL, used_limit numeric(14,2) DEFAULT 0 NOT NULL, status text DEFAULT 'active'::text NOT NULL, source text DEFAULT 'admin_assigned'::text NOT NULL, assigned_by uuid, assigned_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.payment_methods (id uuid DEFAULT gen_random_uuid() NOT NULL, name text NOT NULL, account_name text DEFAULT ''::text NOT NULL, account_number text DEFAULT ''::text NOT NULL, instructions text DEFAULT ''::text NOT NULL, is_active boolean DEFAULT true NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL, logo_path text, qr_image_path text, payment_url text);

CREATE TABLE public.payments (id uuid DEFAULT gen_random_uuid() NOT NULL, installment_id uuid NOT NULL, customer_id uuid NOT NULL, amount numeric(14,2) NOT NULL, method text NOT NULL, proof_storage_path text, status payment_status DEFAULT 'pending'::payment_status NOT NULL, verified_by uuid, verified_at timestamp with time zone, created_at timestamp with time zone DEFAULT now() NOT NULL, doku_payment_transaction_id uuid, dana_payment_transaction_id uuid, mutasiku_payment_transaction_id uuid, tipzy_payment_transaction_id uuid);

CREATE TABLE public.private_documents (id uuid DEFAULT gen_random_uuid() NOT NULL, customer_id uuid NOT NULL, application_id uuid, storage_object_path text NOT NULL, document_type text DEFAULT 'ktp'::text NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.product_variants (id uuid DEFAULT gen_random_uuid() NOT NULL, product_id uuid NOT NULL, sku text, color text DEFAULT ''::text NOT NULL, ram text DEFAULT ''::text NOT NULL, storage text DEFAULT ''::text NOT NULL, cash_price numeric NOT NULL, down_payment numeric DEFAULT 0 NOT NULL, stock integer DEFAULT 0 NOT NULL, is_active boolean DEFAULT true NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.products (id uuid DEFAULT gen_random_uuid() NOT NULL, brand text NOT NULL, model text NOT NULL, description text DEFAULT ''::text NOT NULL, cash_price numeric(14,2) NOT NULL, down_payment numeric(14,2) DEFAULT 0 NOT NULL, monthly_flat_interest numeric(7,4) DEFAULT 0 NOT NULL, available_tenors integer[] DEFAULT ARRAY[3, 6, 9, 12, 18, 24] NOT NULL, stock integer DEFAULT 0 NOT NULL, is_active boolean DEFAULT true NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL, image_path text, specifications jsonb DEFAULT '{}'::jsonb NOT NULL, sku text, category text, compare_at_price numeric, slug text, product_url text, external_image_url text, source_system text, source_original_id text);

CREATE TABLE public.profiles (id uuid NOT NULL, full_name text DEFAULT ''::text NOT NULL, phone text DEFAULT ''::text NOT NULL, role app_role DEFAULT 'customer'::app_role NOT NULL, created_at timestamp with time zone DEFAULT now() NOT NULL, terms_accepted boolean DEFAULT false NOT NULL, terms_accepted_at timestamp with time zone, referral_code text, referred_by_code text, shipping_address text DEFAULT ''::text NOT NULL, avatar_path text);

CREATE TABLE public.refund_requests (id uuid DEFAULT gen_random_uuid() NOT NULL, order_type text NOT NULL, order_id uuid NOT NULL, customer_id uuid NOT NULL, order_number text DEFAULT ''::text NOT NULL, identity_name text NOT NULL, bank_name text NOT NULL, account_number text NOT NULL, reason text NOT NULL, customer_note text DEFAULT ''::text NOT NULL, status text DEFAULT 'submitted'::text NOT NULL, refund_amount numeric(14,2) DEFAULT 0 NOT NULL, admin_note text DEFAULT ''::text NOT NULL, refund_reference text DEFAULT ''::text NOT NULL, reviewed_by uuid, reviewed_at timestamp with time zone, completed_at timestamp with time zone, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL);

CREATE TABLE public.tipzy_payment_transactions (id uuid DEFAULT gen_random_uuid() NOT NULL, customer_id uuid NOT NULL, application_id uuid NOT NULL, transaction_type text NOT NULL, down_payment_submission_id uuid, installment_id uuid, tipzy_transaction_id text, payment_channel text NOT NULL, amount numeric(14,2) NOT NULL, currency text DEFAULT 'IDR'::text NOT NULL, status text DEFAULT 'creating'::text NOT NULL, payment_url text, payment_checkout_url text, qr_string text, virtual_account_number text, payment_code text, payment_instructions jsonb DEFAULT '{}'::jsonb NOT NULL, expires_at timestamp with time zone, paid_at timestamp with time zone, last_webhook_at timestamp with time zone, last_webhook_payload jsonb, failure_reason text, created_at timestamp with time zone DEFAULT now() NOT NULL, updated_at timestamp with time zone DEFAULT now() NOT NULL);

ALTER TABLE public.account_suspensions ADD CONSTRAINT account_suspensions_pkey PRIMARY KEY (user_id);

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_order_number_key UNIQUE (order_number);

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_pkey PRIMARY KEY (id);

ALTER TABLE public.cash_purchase_payment_transactions ADD CONSTRAINT cash_purchase_payment_transactions_pkey PRIMARY KEY (id);

ALTER TABLE public.cash_purchase_payment_transactions ADD CONSTRAINT cash_purchase_payment_transactions_tipzy_transaction_id_key UNIQUE (tipzy_transaction_id);

ALTER TABLE public.chat_conversations ADD CONSTRAINT chat_conversations_customer_id_key UNIQUE (customer_id);

ALTER TABLE public.chat_conversations ADD CONSTRAINT chat_conversations_pkey PRIMARY KEY (id);

ALTER TABLE public.chat_messages ADD CONSTRAINT chat_messages_pkey PRIMARY KEY (id);

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_pkey PRIMARY KEY (id);

ALTER TABLE public.credit_contracts ADD CONSTRAINT credit_contracts_application_id_key UNIQUE (application_id);

ALTER TABLE public.credit_contracts ADD CONSTRAINT credit_contracts_pkey PRIMARY KEY (id);

ALTER TABLE public.customer_addresses ADD CONSTRAINT customer_addresses_pkey PRIMARY KEY (id);

ALTER TABLE public.customer_notifications ADD CONSTRAINT customer_notifications_pkey PRIMARY KEY (id);

ALTER TABLE public.customer_verifications ADD CONSTRAINT customer_verifications_customer_id_key UNIQUE (customer_id);

ALTER TABLE public.customer_verifications ADD CONSTRAINT customer_verifications_pkey PRIMARY KEY (id);

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT dana_payment_transactions_doku_transaction_id_key UNIQUE (dana_transaction_id);

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT dana_payment_transactions_merchant_order_id_key UNIQUE (merchant_order_id);

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT dana_payment_transactions_pkey PRIMARY KEY (id);

ALTER TABLE public.device_push_tokens ADD CONSTRAINT device_push_tokens_pkey PRIMARY KEY (token);

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_payment_transactions_doku_transaction_id_key UNIQUE (doku_transaction_id);

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_payment_transactions_merchant_order_id_key UNIQUE (merchant_order_id);

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_payment_transactions_pkey PRIMARY KEY (id);

ALTER TABLE public.doku_webhook_events ADD CONSTRAINT doku_webhook_events_event_key_key UNIQUE (event_key);

ALTER TABLE public.doku_webhook_events ADD CONSTRAINT doku_webhook_events_pkey PRIMARY KEY (id);

ALTER TABLE public.down_payment_submissions ADD CONSTRAINT down_payment_submissions_application_id_key UNIQUE (application_id);

ALTER TABLE public.down_payment_submissions ADD CONSTRAINT down_payment_submissions_pkey PRIMARY KEY (id);

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_event_id_key UNIQUE (event_id);

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_external_id_key UNIQUE (external_id);

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_fintar_transaction_id_key UNIQUE (fintar_transaction_id);

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_pkey PRIMARY KEY (id);

ALTER TABLE public.installments ADD CONSTRAINT installments_contract_id_installment_number_key UNIQUE (contract_id, installment_number);

ALTER TABLE public.installments ADD CONSTRAINT installments_pkey PRIMARY KEY (id);

ALTER TABLE public.marketing_referral_codes ADD CONSTRAINT marketing_referral_codes_code_key UNIQUE (code);

ALTER TABLE public.marketing_referral_codes ADD CONSTRAINT marketing_referral_codes_pkey PRIMARY KEY (id);

ALTER TABLE public.merchant_stores ADD CONSTRAINT merchant_stores_merchant_name_branch_name_key UNIQUE (merchant_name, branch_name);

ALTER TABLE public.merchant_stores ADD CONSTRAINT merchant_stores_pkey PRIMARY KEY (id);

ALTER TABLE public.mutasiku_payment_transactions ADD CONSTRAINT mutasiku_payment_transactions_merchant_order_id_key UNIQUE (merchant_order_id);

ALTER TABLE public.mutasiku_payment_transactions ADD CONSTRAINT mutasiku_payment_transactions_mutasiku_payment_id_key UNIQUE (mutasiku_payment_id);

ALTER TABLE public.mutasiku_payment_transactions ADD CONSTRAINT mutasiku_payment_transactions_pkey PRIMARY KEY (id);

ALTER TABLE public.paylater_accounts ADD CONSTRAINT paylater_accounts_pkey PRIMARY KEY (customer_id);

ALTER TABLE public.payment_methods ADD CONSTRAINT payment_methods_pkey PRIMARY KEY (id);

ALTER TABLE public.payments ADD CONSTRAINT payments_pkey PRIMARY KEY (id);

ALTER TABLE public.private_documents ADD CONSTRAINT private_documents_pkey PRIMARY KEY (id);

ALTER TABLE public.product_variants ADD CONSTRAINT product_variants_pkey PRIMARY KEY (id);

ALTER TABLE public.products ADD CONSTRAINT products_pkey PRIMARY KEY (id);

ALTER TABLE public.profiles ADD CONSTRAINT profiles_pkey PRIMARY KEY (id);

ALTER TABLE public.refund_requests ADD CONSTRAINT refund_requests_order_type_order_id_key UNIQUE (order_type, order_id);

ALTER TABLE public.refund_requests ADD CONSTRAINT refund_requests_pkey PRIMARY KEY (id);

ALTER TABLE public.tipzy_payment_transactions ADD CONSTRAINT tipzy_payment_transactions_pkey PRIMARY KEY (id);

ALTER TABLE public.tipzy_payment_transactions ADD CONSTRAINT tipzy_payment_transactions_tipzy_transaction_id_key UNIQUE (tipzy_transaction_id);

ALTER TABLE public.account_suspensions ADD CONSTRAINT account_suspensions_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE public.account_suspensions ADD CONSTRAINT account_suspensions_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id) ON DELETE RESTRICT;

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_product_id_fkey FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE RESTRICT;

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_product_variant_id_fkey FOREIGN KEY (product_variant_id) REFERENCES product_variants(id) ON DELETE SET NULL;

ALTER TABLE public.cash_purchase_payment_transactions ADD CONSTRAINT cash_purchase_payment_transactions_cash_order_id_fkey FOREIGN KEY (cash_order_id) REFERENCES cash_purchase_orders(id) ON DELETE RESTRICT;

ALTER TABLE public.cash_purchase_payment_transactions ADD CONSTRAINT cash_purchase_payment_transactions_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id) ON DELETE RESTRICT;

ALTER TABLE public.chat_conversations ADD CONSTRAINT chat_conversations_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.chat_messages ADD CONSTRAINT chat_messages_conversation_id_fkey FOREIGN KEY (conversation_id) REFERENCES chat_conversations(id) ON DELETE CASCADE;

ALTER TABLE public.chat_messages ADD CONSTRAINT chat_messages_sender_id_fkey FOREIGN KEY (sender_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id);

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_payment_method_id_fkey FOREIGN KEY (payment_method_id) REFERENCES payment_methods(id) ON DELETE SET NULL;

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_product_id_fkey FOREIGN KEY (product_id) REFERENCES products(id);

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_product_variant_id_fkey FOREIGN KEY (product_variant_id) REFERENCES product_variants(id) ON DELETE SET NULL;

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES profiles(id);

ALTER TABLE public.credit_contracts ADD CONSTRAINT credit_contracts_application_id_fkey FOREIGN KEY (application_id) REFERENCES credit_applications(id);

ALTER TABLE public.credit_contracts ADD CONSTRAINT credit_contracts_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id);

ALTER TABLE public.credit_contracts ADD CONSTRAINT credit_contracts_product_id_fkey FOREIGN KEY (product_id) REFERENCES products(id);

ALTER TABLE public.customer_addresses ADD CONSTRAINT customer_addresses_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id) ON DELETE CASCADE;

ALTER TABLE public.customer_notifications ADD CONSTRAINT customer_notifications_application_id_fkey FOREIGN KEY (application_id) REFERENCES credit_applications(id) ON DELETE CASCADE;

ALTER TABLE public.customer_notifications ADD CONSTRAINT customer_notifications_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.customer_verifications ADD CONSTRAINT customer_verifications_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id) ON DELETE CASCADE;

ALTER TABLE public.customer_verifications ADD CONSTRAINT customer_verifications_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES profiles(id);

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT dana_payment_transactions_application_id_fkey FOREIGN KEY (application_id) REFERENCES credit_applications(id) ON DELETE CASCADE;

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT dana_payment_transactions_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT dana_payment_transactions_down_payment_submission_id_fkey FOREIGN KEY (down_payment_submission_id) REFERENCES down_payment_submissions(id) ON DELETE SET NULL;

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT dana_payment_transactions_installment_id_fkey FOREIGN KEY (installment_id) REFERENCES installments(id) ON DELETE SET NULL;

ALTER TABLE public.device_push_tokens ADD CONSTRAINT device_push_tokens_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE;

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_payment_transactions_application_id_fkey FOREIGN KEY (application_id) REFERENCES credit_applications(id) ON DELETE CASCADE;

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_payment_transactions_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_payment_transactions_down_payment_submission_id_fkey FOREIGN KEY (down_payment_submission_id) REFERENCES down_payment_submissions(id) ON DELETE SET NULL;

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_payment_transactions_installment_id_fkey FOREIGN KEY (installment_id) REFERENCES installments(id) ON DELETE SET NULL;

ALTER TABLE public.down_payment_submissions ADD CONSTRAINT down_payment_submissions_application_id_fkey FOREIGN KEY (application_id) REFERENCES credit_applications(id) ON DELETE CASCADE;

ALTER TABLE public.down_payment_submissions ADD CONSTRAINT down_payment_submissions_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.down_payment_submissions ADD CONSTRAINT down_payment_submissions_verified_by_fkey FOREIGN KEY (verified_by) REFERENCES auth.users(id);

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_application_id_fkey FOREIGN KEY (application_id) REFERENCES credit_applications(id) ON DELETE CASCADE;

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_down_payment_submission_id_fkey FOREIGN KEY (down_payment_submission_id) REFERENCES down_payment_submissions(id) ON DELETE SET NULL;

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_installment_id_fkey FOREIGN KEY (installment_id) REFERENCES installments(id) ON DELETE SET NULL;

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_payment_id_fkey FOREIGN KEY (payment_id) REFERENCES payments(id) ON DELETE SET NULL;

ALTER TABLE public.installments ADD CONSTRAINT installments_contract_id_fkey FOREIGN KEY (contract_id) REFERENCES credit_contracts(id) ON DELETE CASCADE;

ALTER TABLE public.mutasiku_payment_transactions ADD CONSTRAINT mutasiku_payment_transactions_application_id_fkey FOREIGN KEY (application_id) REFERENCES credit_applications(id) ON DELETE RESTRICT;

ALTER TABLE public.mutasiku_payment_transactions ADD CONSTRAINT mutasiku_payment_transactions_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES auth.users(id) ON DELETE RESTRICT;

ALTER TABLE public.mutasiku_payment_transactions ADD CONSTRAINT mutasiku_payment_transactions_down_payment_submission_id_fkey FOREIGN KEY (down_payment_submission_id) REFERENCES down_payment_submissions(id) ON DELETE RESTRICT;

ALTER TABLE public.mutasiku_payment_transactions ADD CONSTRAINT mutasiku_payment_transactions_installment_id_fkey FOREIGN KEY (installment_id) REFERENCES installments(id) ON DELETE RESTRICT;

ALTER TABLE public.paylater_accounts ADD CONSTRAINT paylater_accounts_assigned_by_fkey FOREIGN KEY (assigned_by) REFERENCES profiles(id);

ALTER TABLE public.paylater_accounts ADD CONSTRAINT paylater_accounts_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id) ON DELETE CASCADE;

ALTER TABLE public.payments ADD CONSTRAINT payments_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id);

ALTER TABLE public.payments ADD CONSTRAINT payments_dana_payment_transaction_id_fkey FOREIGN KEY (dana_payment_transaction_id) REFERENCES dana_payment_transactions(id) ON DELETE SET NULL;

ALTER TABLE public.payments ADD CONSTRAINT payments_doku_payment_transaction_id_fkey FOREIGN KEY (doku_payment_transaction_id) REFERENCES doku_payment_transactions(id) ON DELETE SET NULL;

ALTER TABLE public.payments ADD CONSTRAINT payments_installment_id_fkey FOREIGN KEY (installment_id) REFERENCES installments(id);

ALTER TABLE public.payments ADD CONSTRAINT payments_mutasiku_payment_transaction_id_fkey FOREIGN KEY (mutasiku_payment_transaction_id) REFERENCES mutasiku_payment_transactions(id) ON DELETE RESTRICT;

ALTER TABLE public.payments ADD CONSTRAINT payments_tipzy_payment_transaction_id_fkey FOREIGN KEY (tipzy_payment_transaction_id) REFERENCES tipzy_payment_transactions(id);

ALTER TABLE public.payments ADD CONSTRAINT payments_verified_by_fkey FOREIGN KEY (verified_by) REFERENCES profiles(id);

ALTER TABLE public.private_documents ADD CONSTRAINT private_documents_application_id_fkey FOREIGN KEY (application_id) REFERENCES credit_applications(id) ON DELETE CASCADE;

ALTER TABLE public.private_documents ADD CONSTRAINT private_documents_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id);

ALTER TABLE public.product_variants ADD CONSTRAINT product_variants_product_id_fkey FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE;

ALTER TABLE public.profiles ADD CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.refund_requests ADD CONSTRAINT refund_requests_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id) ON DELETE RESTRICT;

ALTER TABLE public.refund_requests ADD CONSTRAINT refund_requests_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES profiles(id);

ALTER TABLE public.tipzy_payment_transactions ADD CONSTRAINT tipzy_payment_transactions_application_id_fkey FOREIGN KEY (application_id) REFERENCES credit_applications(id) ON DELETE RESTRICT;

ALTER TABLE public.tipzy_payment_transactions ADD CONSTRAINT tipzy_payment_transactions_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES profiles(id) ON DELETE RESTRICT;

ALTER TABLE public.tipzy_payment_transactions ADD CONSTRAINT tipzy_payment_transactions_down_payment_submission_id_fkey FOREIGN KEY (down_payment_submission_id) REFERENCES down_payment_submissions(id) ON DELETE RESTRICT;

ALTER TABLE public.tipzy_payment_transactions ADD CONSTRAINT tipzy_payment_transactions_installment_id_fkey FOREIGN KEY (installment_id) REFERENCES installments(id) ON DELETE RESTRICT;

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_merchant_name_check CHECK ((merchant_name = ANY (ARRAY['MyPay'::text, 'Erafone'::text, 'Erablue'::text, 'Topsell'::text, 'Sentraponsel'::text, 'Xiaomi Online Store'::text])));

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_paylater_amounts_check CHECK (((down_payment_amount >= (0)::numeric) AND (financed_amount >= (0)::numeric) AND (monthly_installment >= (0)::numeric) AND (limit_reserved_amount >= (0)::numeric)));

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_payment_status_check CHECK ((payment_status = ANY (ARRAY['unpaid'::text, 'pending'::text, 'paid'::text, 'failed'::text, 'cancelled'::text])));

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_purchase_type_check CHECK ((purchase_type = ANY (ARRAY['cash'::text, 'paylater'::text])));

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_shipping_method_check CHECK ((shipping_method = ANY (ARRAY['JNE (Reguler)'::text, 'JNT (Reguler)'::text, 'Lion parcel'::text, 'Pengiriman standar'::text, 'Pengiriman instan'::text, 'Ambil Di Toko'::text])));

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_shipping_status_check CHECK ((shipping_status = ANY (ARRAY['Menunggu pembayaran uang muka'::text, 'Menunggu diproses merchant'::text, 'Di proses'::text, 'Di kirim'::text, 'Telah sampai tujuan'::text, 'Dibatalkan pelanggan'::text])));

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_orders_unit_price_check CHECK ((unit_price > (0)::numeric));

ALTER TABLE public.cash_purchase_orders ADD CONSTRAINT cash_purchase_pickup_details_check CHECK (((shipping_method <> 'Ambil Di Toko'::text) OR ((pickup_store_name IS NOT NULL) AND (length(TRIM(BOTH FROM pickup_store_name)) > 0) AND (pickup_store_address IS NOT NULL) AND (length(TRIM(BOTH FROM pickup_store_address)) > 0) AND ((pickup_store_latitude >= ('-90'::integer)::double precision) AND (pickup_store_latitude <= (90)::double precision)) AND ((pickup_store_longitude >= ('-180'::integer)::double precision) AND (pickup_store_longitude <= (180)::double precision)) AND ((pickup_store_distance_km >= (20)::numeric) AND (pickup_store_distance_km <= (50)::numeric))))) NOT VALID;

ALTER TABLE public.cash_purchase_payment_transactions ADD CONSTRAINT cash_purchase_payment_transactions_amount_check CHECK ((amount > (0)::numeric));

ALTER TABLE public.cash_purchase_payment_transactions ADD CONSTRAINT cash_purchase_payment_transactions_currency_check CHECK ((currency = 'IDR'::text));

ALTER TABLE public.cash_purchase_payment_transactions ADD CONSTRAINT cash_purchase_payment_transactions_status_check CHECK ((status = ANY (ARRAY['creating'::text, 'pending'::text, 'paid'::text, 'expired'::text, 'cancelled'::text, 'failed'::text])));

ALTER TABLE public.chat_conversations ADD CONSTRAINT chat_conversations_status_check CHECK ((status = ANY (ARRAY['open'::text, 'closed'::text])));

ALTER TABLE public.chat_messages ADD CONSTRAINT chat_messages_message_check CHECK (((char_length(TRIM(BOTH FROM message)) >= 1) AND (char_length(TRIM(BOTH FROM message)) <= 4000)));

ALTER TABLE public.chat_messages ADD CONSTRAINT chat_messages_sender_role_check CHECK ((sender_role = ANY (ARRAY['admin'::text, 'customer'::text])));

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_cancellation_source_check CHECK (((cancellation_source IS NULL) OR (cancellation_source = ANY (ARRAY['customer'::text, 'system'::text]))));

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_merchant_name_check CHECK ((merchant_name = ANY (ARRAY['MyPay'::text, 'Erafone'::text, 'Erablue'::text, 'Topsell'::text, 'Sentraponsel'::text, 'Xiaomi Online Store'::text])));

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_proposed_down_payment_check CHECK ((proposed_down_payment >= (0)::numeric));

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_shipping_method_check CHECK ((shipping_method = ANY (ARRAY['JNE (Reguler)'::text, 'JNT (Reguler)'::text, 'Lion parcel'::text, 'Ambil Di Toko'::text])));

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_shipping_status_check CHECK ((shipping_status = ANY (ARRAY['Di proses'::text, 'Di kirim'::text, 'Telah sampai tujuan'::text])));

ALTER TABLE public.credit_applications ADD CONSTRAINT credit_applications_tenor_months_check CHECK ((tenor_months = ANY (ARRAY[3, 6, 9, 12, 18, 24])));

ALTER TABLE public.credit_contracts ADD CONSTRAINT credit_contracts_contract_status_check CHECK ((contract_status = ANY (ARRAY['pending_signature'::text, 'signed'::text, 'legacy'::text])));

ALTER TABLE public.customer_verifications ADD CONSTRAINT customer_verifications_monthly_salary_check CHECK ((monthly_salary > (0)::numeric));

ALTER TABLE public.customer_verifications ADD CONSTRAINT customer_verifications_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'reviewing'::text, 'approved'::text, 'rejected'::text])));

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT doku_payment_transactions_amount_check CHECK ((amount > (0)::numeric));

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT doku_payment_transactions_currency_check CHECK ((currency = 'IDR'::text));

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT doku_payment_transactions_status_check CHECK ((status = ANY (ARRAY['creating'::text, 'pending'::text, 'paid'::text, 'expired'::text, 'failed'::text, 'cancelled'::text])));

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT doku_payment_transactions_transaction_type_check CHECK ((transaction_type = ANY (ARRAY['down_payment'::text, 'installment'::text])));

ALTER TABLE public.dana_payment_transactions ADD CONSTRAINT doku_transaction_target_check CHECK ((((transaction_type = 'down_payment'::text) AND (down_payment_submission_id IS NOT NULL) AND (installment_id IS NULL)) OR ((transaction_type = 'installment'::text) AND (installment_id IS NOT NULL) AND (down_payment_submission_id IS NULL))));

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_payment_transactions_amount_check CHECK ((amount > (0)::numeric));

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_payment_transactions_currency_check CHECK ((currency = 'IDR'::text));

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_payment_transactions_status_check CHECK ((status = ANY (ARRAY['creating'::text, 'pending'::text, 'paid'::text, 'expired'::text, 'failed'::text, 'cancelled'::text])));

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_payment_transactions_transaction_type_check CHECK ((transaction_type = ANY (ARRAY['down_payment'::text, 'installment'::text])));

ALTER TABLE public.doku_payment_transactions ADD CONSTRAINT doku_transaction_target_check CHECK ((((transaction_type = 'down_payment'::text) AND (down_payment_submission_id IS NOT NULL) AND (installment_id IS NULL)) OR ((transaction_type = 'installment'::text) AND (installment_id IS NOT NULL) AND (down_payment_submission_id IS NULL))));

ALTER TABLE public.down_payment_submissions ADD CONSTRAINT down_payment_submissions_status_check CHECK ((status = ANY (ARRAY['pending_review'::text, 'verified'::text, 'rejected'::text])));

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_amount_check CHECK ((amount > (0)::numeric));

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_payment_type_check CHECK ((payment_type = ANY (ARRAY['down_payment'::text, 'installment'::text])));

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_gateway_transactions_status_check CHECK ((status = ANY (ARRAY['creating'::text, 'pending'::text, 'succeeded'::text, 'expired'::text, 'failed'::text])));

ALTER TABLE public.fintar_gateway_transactions ADD CONSTRAINT fintar_source_check CHECK ((((payment_type = 'down_payment'::text) AND (installment_id IS NULL) AND (down_payment_submission_id IS NOT NULL) AND (payment_id IS NULL)) OR ((payment_type = 'installment'::text) AND (installment_id IS NOT NULL) AND (down_payment_submission_id IS NULL) AND (payment_id IS NOT NULL))));

ALTER TABLE public.installments ADD CONSTRAINT installments_amount_due_check CHECK ((amount_due >= (0)::numeric));

ALTER TABLE public.installments ADD CONSTRAINT installments_amount_paid_check CHECK ((amount_paid >= (0)::numeric));

ALTER TABLE public.merchant_stores ADD CONSTRAINT merchant_stores_address_status_check CHECK ((address_status = ANY (ARRAY['address_listed'::text, 'city_only'::text, 'needs_review'::text])));

ALTER TABLE public.mutasiku_payment_transactions ADD CONSTRAINT mutasiku_payment_target_check CHECK ((((transaction_type = 'down_payment'::text) AND (down_payment_submission_id IS NOT NULL) AND (installment_id IS NULL)) OR ((transaction_type = 'installment'::text) AND (installment_id IS NOT NULL) AND (down_payment_submission_id IS NULL))));

ALTER TABLE public.mutasiku_payment_transactions ADD CONSTRAINT mutasiku_payment_transactions_amount_check CHECK ((amount > (0)::numeric));

ALTER TABLE public.mutasiku_payment_transactions ADD CONSTRAINT mutasiku_payment_transactions_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'paid'::text, 'expired'::text, 'failed'::text])));

ALTER TABLE public.mutasiku_payment_transactions ADD CONSTRAINT mutasiku_payment_transactions_transaction_type_check CHECK ((transaction_type = ANY (ARRAY['down_payment'::text, 'installment'::text])));

ALTER TABLE public.paylater_accounts ADD CONSTRAINT paylater_accounts_credit_limit_check CHECK ((credit_limit >= (0)::numeric));

ALTER TABLE public.paylater_accounts ADD CONSTRAINT paylater_accounts_source_check CHECK ((source = ANY (ARRAY['admin_assigned'::text, 'legacy_approved_migration'::text])));

ALTER TABLE public.paylater_accounts ADD CONSTRAINT paylater_accounts_status_check CHECK ((status = ANY (ARRAY['active'::text, 'suspended'::text])));

ALTER TABLE public.paylater_accounts ADD CONSTRAINT paylater_accounts_used_limit_check CHECK ((used_limit >= (0)::numeric));

ALTER TABLE public.payments ADD CONSTRAINT payments_amount_check CHECK ((amount > (0)::numeric));

ALTER TABLE public.payments ADD CONSTRAINT payments_method_check CHECK ((method = ANY (ARRAY['bank_transfer'::text, 'qris'::text, 'in_person'::text, 'fintar_sandbox'::text, 'doku_direct_api'::text])));

ALTER TABLE public.product_variants ADD CONSTRAINT product_variants_cash_price_check CHECK ((cash_price >= (0)::numeric));

ALTER TABLE public.product_variants ADD CONSTRAINT product_variants_down_payment_check CHECK ((down_payment >= (0)::numeric));

ALTER TABLE public.product_variants ADD CONSTRAINT product_variants_stock_check CHECK ((stock >= 0));

ALTER TABLE public.products ADD CONSTRAINT products_cash_price_check CHECK ((cash_price >= (0)::numeric));

ALTER TABLE public.products ADD CONSTRAINT products_check CHECK ((down_payment <= cash_price));

ALTER TABLE public.products ADD CONSTRAINT products_down_payment_check CHECK ((down_payment >= (0)::numeric));

ALTER TABLE public.products ADD CONSTRAINT products_monthly_flat_interest_check CHECK ((monthly_flat_interest >= (0)::numeric));

ALTER TABLE public.products ADD CONSTRAINT products_stock_check CHECK ((stock >= 0));

ALTER TABLE public.refund_requests ADD CONSTRAINT refund_requests_account_number_check CHECK ((account_number ~ '^[0-9]{5,30}$'::text));

ALTER TABLE public.refund_requests ADD CONSTRAINT refund_requests_bank_name_check CHECK (((length(TRIM(BOTH FROM bank_name)) >= 2) AND (length(TRIM(BOTH FROM bank_name)) <= 80)));

ALTER TABLE public.refund_requests ADD CONSTRAINT refund_requests_identity_name_check CHECK (((length(TRIM(BOTH FROM identity_name)) >= 3) AND (length(TRIM(BOTH FROM identity_name)) <= 160)));

ALTER TABLE public.refund_requests ADD CONSTRAINT refund_requests_order_type_check CHECK ((order_type = ANY (ARRAY['credit'::text, 'cash'::text])));

ALTER TABLE public.refund_requests ADD CONSTRAINT refund_requests_reason_check CHECK (((length(TRIM(BOTH FROM reason)) >= 3) AND (length(TRIM(BOTH FROM reason)) <= 120)));

ALTER TABLE public.refund_requests ADD CONSTRAINT refund_requests_refund_amount_check CHECK ((refund_amount >= (0)::numeric));

ALTER TABLE public.refund_requests ADD CONSTRAINT refund_requests_status_check CHECK ((status = ANY (ARRAY['submitted'::text, 'approved'::text, 'rejected'::text, 'processing'::text, 'completed'::text])));

ALTER TABLE public.tipzy_payment_transactions ADD CONSTRAINT tipzy_payment_transactions_amount_check CHECK ((amount > (0)::numeric));

ALTER TABLE public.tipzy_payment_transactions ADD CONSTRAINT tipzy_payment_transactions_currency_check CHECK ((currency = 'IDR'::text));

ALTER TABLE public.tipzy_payment_transactions ADD CONSTRAINT tipzy_payment_transactions_status_check CHECK ((status = ANY (ARRAY['creating'::text, 'pending'::text, 'paid'::text, 'expired'::text, 'cancelled'::text, 'failed'::text])));

ALTER TABLE public.tipzy_payment_transactions ADD CONSTRAINT tipzy_payment_transactions_transaction_type_check CHECK ((transaction_type = ANY (ARRAY['down_payment'::text, 'installment'::text])));

ALTER TABLE public.tipzy_payment_transactions ADD CONSTRAINT tipzy_transaction_target_check CHECK ((((transaction_type = 'down_payment'::text) AND (down_payment_submission_id IS NOT NULL) AND (installment_id IS NULL)) OR ((transaction_type = 'installment'::text) AND (installment_id IS NOT NULL) AND (down_payment_submission_id IS NULL))));

CREATE INDEX cash_purchase_orders_customer_created_idx ON public.cash_purchase_orders USING btree (customer_id, created_at DESC);

CREATE INDEX cash_purchase_orders_customer_merchant_idx ON public.cash_purchase_orders USING btree (customer_id, merchant_name, created_at DESC);

CREATE INDEX cash_purchase_orders_payment_status_idx ON public.cash_purchase_orders USING btree (payment_status);

CREATE INDEX cash_purchase_payment_order_idx ON public.cash_purchase_payment_transactions USING btree (cash_order_id, created_at DESC);

CREATE INDEX chat_messages_conversation_created_idx ON public.chat_messages USING btree (conversation_id, created_at);

CREATE INDEX credit_applications_customer_merchant_idx ON public.credit_applications USING btree (customer_id, merchant_name, created_at DESC);

CREATE UNIQUE INDEX credit_applications_order_number_uidx ON public.credit_applications USING btree (order_number);

CREATE INDEX credit_applications_payment_method_id_idx ON public.credit_applications USING btree (payment_method_id);

CREATE INDEX customer_addresses_customer_created_idx ON public.customer_addresses USING btree (customer_id, created_at DESC);

CREATE INDEX dana_payment_transactions_application_id_idx ON public.dana_payment_transactions USING btree (application_id);

CREATE INDEX dana_payment_transactions_application_idx ON public.dana_payment_transactions USING btree (application_id);

CREATE INDEX dana_payment_transactions_customer_created_idx ON public.dana_payment_transactions USING btree (customer_id, created_at DESC);

CREATE INDEX dana_payment_transactions_customer_id_created_at_idx ON public.dana_payment_transactions USING btree (customer_id, created_at DESC);

CREATE INDEX dana_payment_transactions_status_expires_at_idx ON public.dana_payment_transactions USING btree (status, expires_at);

CREATE INDEX dana_payment_transactions_status_expiry_idx ON public.dana_payment_transactions USING btree (status, expires_at);

CREATE INDEX device_push_tokens_user_id_idx ON public.device_push_tokens USING btree (user_id);

CREATE INDEX doku_payment_transactions_application_idx ON public.doku_payment_transactions USING btree (application_id);

CREATE INDEX doku_payment_transactions_customer_created_idx ON public.doku_payment_transactions USING btree (customer_id, created_at DESC);

CREATE INDEX doku_payment_transactions_status_expiry_idx ON public.doku_payment_transactions USING btree (status, expires_at);

CREATE INDEX doku_webhook_events_order_idx ON public.doku_webhook_events USING btree (merchant_order_id);

CREATE INDEX down_payment_submissions_active_created_idx ON public.down_payment_submissions USING btree (created_at DESC) WHERE (is_archived = false);

CREATE INDEX fintar_gateway_customer_created_idx ON public.fintar_gateway_transactions USING btree (customer_id, created_at DESC);

CREATE INDEX merchant_stores_geo_idx ON public.merchant_stores USING btree (latitude, longitude);

CREATE INDEX merchant_stores_merchant_city_idx ON public.merchant_stores USING btree (merchant_name, city_regency);

CREATE INDEX mutasiku_payment_customer_created_idx ON public.mutasiku_payment_transactions USING btree (customer_id, created_at DESC);

CREATE INDEX mutasiku_payment_status_expiry_idx ON public.mutasiku_payment_transactions USING btree (status, expires_at);

CREATE INDEX paylater_accounts_assigned_by_idx ON public.paylater_accounts USING btree (assigned_by);

CREATE UNIQUE INDEX payments_dana_payment_transaction_id_key ON public.payments USING btree (dana_payment_transaction_id) WHERE (dana_payment_transaction_id IS NOT NULL);

CREATE UNIQUE INDEX payments_doku_payment_transaction_id_uidx ON public.payments USING btree (doku_payment_transaction_id) WHERE (doku_payment_transaction_id IS NOT NULL);

CREATE UNIQUE INDEX payments_mutasiku_transaction_unique ON public.payments USING btree (mutasiku_payment_transaction_id) WHERE (mutasiku_payment_transaction_id IS NOT NULL);

CREATE UNIQUE INDEX payments_tipzy_payment_transaction_uidx ON public.payments USING btree (tipzy_payment_transaction_id) WHERE (tipzy_payment_transaction_id IS NOT NULL);

CREATE INDEX product_variants_product_active_idx ON public.product_variants USING btree (product_id, is_active);

CREATE UNIQUE INDEX products_source_original_id_uidx ON public.products USING btree (source_system, source_original_id) WHERE ((source_system IS NOT NULL) AND (source_original_id IS NOT NULL));

CREATE UNIQUE INDEX products_source_sku_uidx ON public.products USING btree (source_system, sku) WHERE ((source_system IS NOT NULL) AND (sku IS NOT NULL));

CREATE UNIQUE INDEX profiles_referral_code_uidx ON public.profiles USING btree (upper(referral_code)) WHERE (referral_code IS NOT NULL);

CREATE INDEX refund_requests_customer_created_idx ON public.refund_requests USING btree (customer_id, created_at DESC);

CREATE INDEX refund_requests_status_created_idx ON public.refund_requests USING btree (status, created_at DESC);

CREATE INDEX tipzy_payment_transactions_application_idx ON public.tipzy_payment_transactions USING btree (application_id);

CREATE INDEX tipzy_payment_transactions_customer_created_idx ON public.tipzy_payment_transactions USING btree (customer_id, created_at DESC);

CREATE INDEX tipzy_payment_transactions_status_expiry_idx ON public.tipzy_payment_transactions USING btree (status, expires_at);

ALTER TABLE public."account_suspensions" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."cash_purchase_orders" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."cash_purchase_payment_transactions" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."chat_conversations" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."chat_messages" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."credit_applications" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."credit_contracts" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."customer_addresses" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."customer_notifications" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."customer_verifications" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."dana_payment_transactions" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."device_push_tokens" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."doku_payment_transactions" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."doku_webhook_events" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."down_payment_submissions" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."fintar_gateway_transactions" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."installments" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."marketing_referral_codes" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."merchant_stores" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."mutasiku_payment_transactions" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."paylater_accounts" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."payment_methods" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."payments" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."private_documents" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."product_variants" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."products" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."profiles" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."refund_requests" ENABLE ROW LEVEL SECURITY;

ALTER TABLE public."tipzy_payment_transactions" ENABLE ROW LEVEL SECURITY;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.create_customer_application_notification()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if TG_OP = 'INSERT' then
    insert into public.customer_notifications(customer_id, application_id, title, message, notification_type)
    values (NEW.customer_id, NEW.id, 'Pengajuan diterima',
      'Aplikasi pengajuan anda telah kami terima dan tim kami akan melakukan verifikasi.', 'application');
    return NEW;
  end if;

  if NEW.status is distinct from OLD.status then
    insert into public.customer_notifications(customer_id, application_id, title, message, notification_type)
    values (
      NEW.customer_id, NEW.id,
      case NEW.status::text
        when 'reviewing' then 'Pengajuan sedang diperiksa'
        when 'approved' then 'Pengajuan disetujui'
        when 'rejected' then 'Pengajuan belum disetujui'
        when 'cancelled' then 'Pengajuan dibatalkan'
        else 'Pembaruan pengajuan'
      end,
      case NEW.status::text
        when 'reviewing' then 'Tim KreditKu sedang memeriksa data dan dokumen pengajuan Anda.'
        when 'approved' then 'Selamat, pengajuan cicilan Anda telah disetujui. Silakan ikuti petunjuk pembayaran uang muka (DP) di aplikasi.'
        when 'rejected' then 'Mohon maaf, pengajuan Anda belum dapat disetujui. Silakan hubungi Customer Service untuk informasi lebih lanjut.'
        when 'cancelled' then 'Pengajuan cicilan Anda telah dibatalkan.'
        else 'Status pengajuan Anda telah diperbarui menjadi ' || NEW.status::text || '.'
      end,
      'application'
    );
  end if;

  if NEW.shipping_status is distinct from OLD.shipping_status then
    insert into public.customer_notifications(customer_id, application_id, title, message, notification_type)
    values (
      NEW.customer_id, NEW.id, 'Pembaruan pengiriman',
      case NEW.shipping_status
        when 'Di proses' then 'Pesanan HP Anda sedang diproses untuk pengiriman.'
        when 'Di kirim' then 'HP Anda telah dikirim melalui ' || coalesce(NEW.shipping_method, 'kurir pilihan') || '.'
        when 'Telah sampai tujuan' then 'Pengiriman HP Anda telah sampai di tujuan. Terima kasih telah menggunakan KreditKu.'
        else 'Status pengiriman Anda diperbarui menjadi ' || coalesce(NEW.shipping_status, '-') || '.'
      end,
      'shipping'
    );
  end if;
  return NEW;
end;
$function$;

CREATE OR REPLACE FUNCTION private.create_down_payment_notification()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if NEW.status is distinct from OLD.status then
    insert into public.customer_notifications(customer_id, application_id, title, message, notification_type)
    values (
      NEW.customer_id, NEW.application_id,
      case NEW.status when 'verified' then 'Pembayaran DP terverifikasi' when 'rejected' then 'Pembayaran DP perlu diperiksa' else 'Pembaruan pembayaran DP' end,
      case NEW.status
        when 'verified' then 'Pembayaran uang muka (DP) Anda telah diverifikasi Admin. Jadwal cicilan akan tersedia di menu Pengajuan & cicilan.'
        when 'rejected' then 'Konfirmasi pembayaran DP Anda belum dapat diverifikasi. Silakan periksa kembali dan hubungi Customer Service.'
        else 'Status konfirmasi pembayaran DP Anda telah diperbarui.'
      end,
      'payment'
    );
  end if;
  return NEW;
end;
$function$;

CREATE OR REPLACE FUNCTION private.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select exists(select 1 from public.profiles where id=auth.uid() and role='admin'); $function$;

CREATE OR REPLACE FUNCTION public.assign_credit_application_order_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  alphabet constant text := 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  candidate text;
  i integer;
begin
  if new.order_number is not null and length(new.order_number) > 0 then
    return new;
  end if;
  loop
    candidate := '';
    for i in 1..7 loop
      candidate := candidate || substr(alphabet, floor(random() * length(alphabet))::integer + 1, 1);
    end loop;
    exit when not exists (
      select 1 from public.credit_applications
      where order_number = candidate
    );
  end loop;
  new.order_number := candidate;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.assign_profile_referral_code()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.referral_code is null or btrim(new.referral_code) = '' then
    new.referral_code := 'KK' || upper(substr(replace(new.id::text, '-', ''), 1, 10));
  end if;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.cancel_paylater_purchase_order(p_order_id uuid, p_customer_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_order public.cash_purchase_orders%rowtype;
begin
  if auth.uid() is null or auth.uid() is distinct from p_customer_id then
    raise exception 'Sesi pelanggan tidak valid.';
  end if;

  select * into v_order
  from public.cash_purchase_orders
  where id = p_order_id and customer_id = p_customer_id
  for update;

  if not found then raise exception 'Pesanan tidak ditemukan'; end if;
  if v_order.purchase_type <> 'paylater' then
    raise exception 'Pesanan ini bukan MyPay PayLater';
  end if;
  if v_order.payment_status = 'cancelled' then return; end if;
  if v_order.payment_status not in ('pending', 'unpaid', 'failed') then
    raise exception 'Pesanan hanya dapat dibatalkan saat status masih menunggu pembayaran.';
  end if;

  update public.cash_purchase_orders
  set payment_status = 'cancelled',
      shipping_status = 'Dibatalkan pelanggan',
      updated_at = now()
  where id = p_order_id and customer_id = p_customer_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.complete_cash_purchase_tipzy_payment(p_transaction_id uuid, p_paid_at timestamp with time zone, p_paid_amount numeric)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_tx public.cash_purchase_payment_transactions%rowtype; v_order public.cash_purchase_orders%rowtype;
begin
  select * into v_tx from public.cash_purchase_payment_transactions where id=p_transaction_id for update;
  if not found then raise exception 'Cash purchase payment transaction not found'; end if;
  if v_tx.currency<>'IDR' or round(v_tx.amount,2)<>round(p_paid_amount,2) then raise exception 'Cash purchase payment amount or currency mismatch'; end if;
  if v_tx.status='paid' then return; end if;
  if v_tx.status not in ('pending','creating') then raise exception 'Cash purchase payment transaction is not payable'; end if;
  select * into v_order from public.cash_purchase_orders where id=v_tx.cash_order_id for update;
  if not found or v_order.customer_id<>v_tx.customer_id then raise exception 'Cash purchase order not found'; end if;
  if v_order.purchase_type='paylater' and (v_order.payment_status='cancelled' or v_order.paylater_limit_released=true) then
    raise exception 'Pesanan PayLater sudah dibatalkan; pembayaran ini tidak dapat diterapkan ke pesanan tersebut';
  end if;
  if v_order.purchase_type='paylater' and round(v_order.down_payment_amount,2)<>round(p_paid_amount,2) then raise exception 'PayLater down payment amount mismatch'; end if;
  update public.cash_purchase_payment_transactions set status='paid',paid_at=coalesce(p_paid_at,now()),updated_at=now() where id=p_transaction_id;
  if v_order.purchase_type='paylater' then
    update public.cash_purchase_orders set payment_status='dp_paid',payment_method=v_tx.payment_channel,payment_reference=v_tx.tipzy_transaction_id,paid_at=coalesce(p_paid_at,now()),shipping_status='Menunggu diproses merchant',updated_at=now() where id=v_order.id and customer_id=v_tx.customer_id;
  else
    update public.cash_purchase_orders set payment_status='paid',payment_method=v_tx.payment_channel,payment_reference=v_tx.tipzy_transaction_id,paid_at=coalesce(p_paid_at,now()),updated_at=now() where id=v_order.id and customer_id=v_tx.customer_id;
  end if;
end;
$function$;

CREATE OR REPLACE FUNCTION public.complete_dana_payment(p_transaction_id uuid, p_paid_at timestamp with time zone DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_tx public.dana_payment_transactions%rowtype;
  v_installment public.installments%rowtype;
begin
  select * into v_tx
  from public.dana_payment_transactions
  where id = p_transaction_id
  for update;

  if not found then
    raise exception 'DANA transaction not found';
  end if;

  if v_tx.status = 'paid' then
    return jsonb_build_object('ok', true, 'already_paid', true);
  end if;

  if v_tx.status <> 'pending' then
    raise exception 'DANA transaction is not pending';
  end if;

  update public.dana_payment_transactions
  set status = 'paid', paid_at = p_paid_at, updated_at = now()
  where id = p_transaction_id;

  if v_tx.transaction_type = 'down_payment' then
    update public.down_payment_submissions
    set status = 'verified', verified_at = p_paid_at
    where id = v_tx.down_payment_submission_id
      and status = 'pending_review';
    if not found then
      raise exception 'Down payment submission is not pending review';
    end if;
  else
    select * into v_installment
    from public.installments
    where id = v_tx.installment_id
    for update;
    if not found then
      raise exception 'Installment not found';
    end if;

    insert into public.payments (
      installment_id, customer_id, amount, method, status,
      verified_at, dana_payment_transaction_id
    ) values (
      v_tx.installment_id, v_tx.customer_id, v_tx.amount, 'dana_ipg',
      'verified', p_paid_at, p_transaction_id
    )
    on conflict (dana_payment_transaction_id) where dana_payment_transaction_id is not null
    do nothing;

    update public.installments
    set amount_paid = least(amount_due, amount_paid + v_tx.amount),
        paid_at = case when least(amount_due, amount_paid + v_tx.amount) >= amount_due then p_paid_at else paid_at end
    where id = v_tx.installment_id;
  end if;

  return jsonb_build_object('ok', true, 'already_paid', false);
end;
$function$;

CREATE OR REPLACE FUNCTION public.complete_doku_payment(p_transaction_id uuid, p_paid_at timestamp with time zone DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_tx public.doku_payment_transactions%rowtype;
  v_submission public.down_payment_submissions%rowtype;
  v_installment public.installments%rowtype;
begin
  select * into v_tx
  from public.doku_payment_transactions
  where id = p_transaction_id
  for update;

  if not found then
    raise exception 'DOKU transaction not found';
  end if;

  if v_tx.status = 'paid' then
    return jsonb_build_object('ok', true, 'already_paid', true);
  end if;

  if v_tx.status <> 'pending' then
    raise exception 'DOKU transaction is not pending';
  end if;

  update public.doku_payment_transactions
  set status = 'paid', paid_at = p_paid_at, updated_at = now()
  where id = p_transaction_id;

  if v_tx.transaction_type = 'down_payment' then
    update public.down_payment_submissions
    set status = 'verified', verified_at = p_paid_at
    where id = v_tx.down_payment_submission_id
      and status = 'pending_review';
    if not found then
      raise exception 'Down payment submission is not pending review';
    end if;
  else
    select * into v_installment
    from public.installments
    where id = v_tx.installment_id
    for update;
    if not found then
      raise exception 'Installment not found';
    end if;

    insert into public.payments (
      installment_id, customer_id, amount, method, status,
      verified_at, doku_payment_transaction_id
    ) values (
      v_tx.installment_id, v_tx.customer_id, v_tx.amount, 'doku_direct_api',
      'verified', p_paid_at, p_transaction_id
    )
    on conflict (doku_payment_transaction_id) where doku_payment_transaction_id is not null
    do nothing;

    update public.installments
    set amount_paid = least(amount_due, amount_paid + v_tx.amount),
        paid_at = case when least(amount_due, amount_paid + v_tx.amount) >= amount_due then p_paid_at else paid_at end
    where id = v_tx.installment_id;
  end if;

  return jsonb_build_object('ok', true, 'already_paid', false);
end;
$function$;

CREATE OR REPLACE FUNCTION public.complete_mutasiku_payment(p_transaction_id uuid, p_paid_at timestamp with time zone DEFAULT now(), p_paid_amount numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_tx public.mutasiku_payment_transactions%rowtype;
  v_installment public.installments%rowtype;
begin
  select * into v_tx
  from public.mutasiku_payment_transactions
  where id = p_transaction_id
  for update;

  if not found then
    raise exception 'Mutasiku transaction not found';
  end if;

  if v_tx.status = 'paid' then
    return jsonb_build_object('ok', true, 'already_paid', true);
  end if;

  if v_tx.status <> 'pending' then
    raise exception 'Mutasiku transaction is not pending';
  end if;

  if p_paid_amount is not null and round(p_paid_amount, 2) <> round(v_tx.amount, 2) then
    raise exception 'Mutasiku paid amount does not match transaction amount';
  end if;

  update public.mutasiku_payment_transactions
  set status = 'paid', paid_at = coalesce(p_paid_at, now()),
      last_webhook_at = now(), updated_at = now()
  where id = p_transaction_id;

  if v_tx.transaction_type = 'down_payment' then
    update public.down_payment_submissions
    set status = 'verified', verified_at = coalesce(p_paid_at, now())
    where id = v_tx.down_payment_submission_id
      and status = 'pending_review';
    if not found then
      raise exception 'Down payment submission is not pending review';
    end if;
  else
    select * into v_installment
    from public.installments
    where id = v_tx.installment_id
    for update;
    if not found then
      raise exception 'Installment not found';
    end if;

    insert into public.payments (
      installment_id, customer_id, amount, method, status,
      verified_at, mutasiku_payment_transaction_id
    ) values (
      v_tx.installment_id, v_tx.customer_id, v_tx.base_amount, 'mutasiku_gateway',
      'verified', coalesce(p_paid_at, now()), p_transaction_id
    )
    on conflict (mutasiku_payment_transaction_id)
      where mutasiku_payment_transaction_id is not null
      do nothing;

    update public.installments
    set amount_paid = least(amount_due, amount_paid + v_tx.base_amount),
        paid_at = case
          when least(amount_due, amount_paid + v_tx.base_amount) >= amount_due
          then coalesce(p_paid_at, now())
          else paid_at
        end
    where id = v_tx.installment_id;
  end if;

  return jsonb_build_object('ok', true, 'already_paid', false);
end;
$function$;

CREATE OR REPLACE FUNCTION public.complete_tipzy_payment(p_transaction_id uuid, p_paid_at timestamp with time zone DEFAULT now(), p_paid_amount numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_tx public.tipzy_payment_transactions%rowtype;
  v_installment public.installments%rowtype;
  v_paid_at timestamptz := coalesce(p_paid_at, now());
begin
  select * into v_tx
  from public.tipzy_payment_transactions
  where id = p_transaction_id
  for update;

  if not found then
    raise exception 'Tipzy transaction not found';
  end if;

  if v_tx.status = 'paid' then
    return jsonb_build_object('ok', true, 'already_paid', true);
  end if;

  if v_tx.status <> 'pending' then
    raise exception 'Tipzy transaction is not pending';
  end if;

  if p_paid_amount is not null and round(p_paid_amount, 2) <> round(v_tx.amount, 2) then
    raise exception 'Tipzy paid amount does not match transaction amount';
  end if;

  update public.tipzy_payment_transactions
  set status='paid', paid_at=v_paid_at, last_webhook_at=now(), updated_at=now()
  where id=p_transaction_id;

  if v_tx.transaction_type = 'down_payment' then
    update public.down_payment_submissions
    set status='verified', verified_at=v_paid_at
    where id=v_tx.down_payment_submission_id
      and customer_id=v_tx.customer_id
      and status in ('pending_review','pending');
    if not found then
      raise exception 'Down payment submission is not pending review';
    end if;
  else
    select * into v_installment
    from public.installments
    where id=v_tx.installment_id
    for update;

    if not found then
      raise exception 'Installment not found';
    end if;

    insert into public.payments (
      installment_id, customer_id, amount, method, status,
      verified_at, tipzy_payment_transaction_id
    ) values (
      v_tx.installment_id, v_tx.customer_id, v_tx.amount, 'tipzy_gateway',
      'verified', v_paid_at, p_transaction_id
    )
    on conflict (tipzy_payment_transaction_id)
      where tipzy_payment_transaction_id is not null
      do nothing;

    update public.installments
    set amount_paid=least(amount_due, amount_paid + v_tx.amount),
        paid_at=case
          when least(amount_due, amount_paid + v_tx.amount) >= amount_due then v_paid_at
          else paid_at
        end
    where id=v_tx.installment_id;
  end if;

  return jsonb_build_object('ok', true, 'already_paid', false);
end;
$function$;

CREATE OR REPLACE FUNCTION public.create_paylater_purchase_order(p_customer_id uuid, p_product_id uuid, p_variant_id uuid, p_merchant_name text, p_tenor_months integer, p_shipping jsonb)
 RETURNS cash_purchase_orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_account public.paylater_accounts%rowtype;
  v_product public.products%rowtype;
  v_variant public.product_variants%rowtype;
  v_price numeric;
  v_dp numeric;
  v_financed numeric;
  v_interest_rate numeric;
  v_monthly numeric;
  v_order public.cash_purchase_orders%rowtype;
  v_number text;
  v_allowed integer[];
  v_ship text;
  v_recipient text;
  v_phone text;
  v_street text;
  v_rt_rw text;
  v_kel text;
  v_kec text;
  v_city text;
  v_postal text;
begin
  if p_customer_id is null or p_product_id is null then
    raise exception 'Data pelanggan atau produk tidak valid';
  end if;
  if p_tenor_months not in (3,6,9,12,18,24) then
    raise exception 'Tenor tidak tersedia';
  end if;
  v_ship := coalesce(p_shipping->>'shipping_method','');
  if v_ship not in ('Pengiriman standar','Pengiriman instan') then
    raise exception 'Pilih metode pengiriman';
  end if;

  v_recipient := btrim(coalesce(p_shipping->>'recipient_name',''));
  v_phone := btrim(coalesce(p_shipping->>'recipient_phone',''));
  v_street := btrim(coalesce(p_shipping->>'shipping_street',''));
  v_rt_rw := btrim(coalesce(p_shipping->>'shipping_rt_rw',''));
  v_kel := btrim(coalesce(p_shipping->>'shipping_kelurahan',''));
  v_kec := btrim(coalesce(p_shipping->>'shipping_kecamatan',''));
  v_city := btrim(coalesce(p_shipping->>'shipping_city',''));
  v_postal := btrim(coalesce(p_shipping->>'shipping_postal_code',''));
  if v_recipient='' or v_phone='' or v_street='' or v_rt_rw='' or v_kel='' or v_kec='' or v_city='' or v_postal='' then
    raise exception 'Lengkapi seluruh alamat pengiriman';
  end if;

  select * into v_account
  from public.paylater_accounts
  where customer_id=p_customer_id
  for update;
  if not found or v_account.status<>'active' then
    raise exception 'Limit MyPay PayLater belum aktif';
  end if;

  select * into v_product
  from public.products
  where id=p_product_id and is_active=true;
  if not found then raise exception 'Produk tidak tersedia'; end if;

  v_price := v_product.cash_price;
  v_interest_rate := 1.6;
  v_allowed := v_product.available_tenors;

  if not (p_tenor_months=any(v_allowed)) then
    raise exception 'Tenor tidak tersedia untuk produk ini';
  end if;

  if p_variant_id is not null then
    select * into v_variant
    from public.product_variants
    where id=p_variant_id and product_id=p_product_id and is_active=true
    for update;
    if not found or v_variant.stock<=0 then
      raise exception 'Varian produk tidak tersedia atau stok habis';
    end if;
    v_price := v_variant.cash_price;
  elsif v_product.stock<=0 then
    raise exception 'Stok produk tidak tersedia';
  end if;

  v_dp := round(v_price*0.25,0);
  if v_dp<=0 or v_dp>=v_price then
    raise exception 'Harga produk tidak valid untuk uang muka 25 persen';
  end if;

  v_financed := v_price;
  if v_account.credit_limit-v_account.used_limit<v_price then
    raise exception 'Limit MyPay PayLater tidak mencukupi untuk seluruh harga produk';
  end if;
  v_monthly := round((v_financed+(v_financed*v_interest_rate/100*p_tenor_months))/p_tenor_months,0);
  v_number := 'MP'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));

  insert into public.cash_purchase_orders (
    order_number,customer_id,product_id,product_brand,product_model,unit_price,
    recipient_name,recipient_phone,shipping_street,shipping_rt_rw,shipping_kelurahan,shipping_kecamatan,
    shipping_city,shipping_postal_code,shipping_method,shipping_insurance,payment_status,shipping_status,
    merchant_name,product_variant_id,product_variant_snapshot,purchase_type,down_payment_amount,tenor_months,
    financed_amount,monthly_installment,limit_reserved_amount
  ) values (
    v_number,p_customer_id,p_product_id,v_product.brand,v_product.model,v_price,
    v_recipient,v_phone,v_street,v_rt_rw,v_kel,v_kec,
    v_city,v_postal,v_ship,false,
    'pending','Menunggu pembayaran uang muka',
    coalesce(nullif(p_merchant_name,''),'MyPay'),p_variant_id,
    case when p_variant_id is null then '{}'::jsonb
      else jsonb_build_object('id',v_variant.id,'sku',v_variant.sku,'color',v_variant.color,
        'ram',v_variant.ram,'storage',v_variant.storage,'cash_price',v_price,'down_payment',v_dp)
    end,
    'paylater',v_dp,p_tenor_months,v_financed,v_monthly,v_price
  ) returning * into v_order;

  update public.paylater_accounts
  set used_limit=used_limit+v_price,updated_at=now()
  where customer_id=p_customer_id;

  return v_order;
end;
$function$;

CREATE OR REPLACE FUNCTION public.customer_cancel_unpaid_credit_application(p_application_id uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_customer_id uuid := auth.uid();
  v_status text;
begin
  if v_customer_id is null then
    return 'unauthenticated';
  end if;

  select ca.status::text
    into v_status
  from public.credit_applications ca
  where ca.id = p_application_id
    and ca.customer_id = v_customer_id
  for update;

  if not found then
    return 'not_found';
  end if;

  if v_status <> 'approved' then
    return 'not_cancellable';
  end if;

  update public.credit_applications
  set status = 'cancelled',
      cancellation_source = 'customer'
  where id = p_application_id
    and customer_id = v_customer_id
    and status = 'approved';

  if not found then
    return 'not_cancellable';
  end if;

  return 'cancelled';
end;
$function$;

CREATE OR REPLACE FUNCTION public.enforce_unique_profile_phone()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_phone text;
begin
  v_phone := pg_catalog.regexp_replace(coalesce(new.phone, ''), '[^0-9]', '', 'g');

  if pg_catalog.left(v_phone, 2) = '62' then
    v_phone := '0' || pg_catalog.substr(v_phone, 3);
  elsif pg_catalog.left(v_phone, 1) = '8' then
    v_phone := '0' || v_phone;
  end if;

  if v_phone = '' then
    raise exception 'Nomor HP wajib diisi dengan benar.';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_phone, 0));

  if exists (
    select 1
    from public.profiles p
    where p.id is distinct from new.id
      and (
        case
          when pg_catalog.left(pg_catalog.regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 2) = '62'
            then '0' || pg_catalog.substr(pg_catalog.regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 3)
          when pg_catalog.left(pg_catalog.regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 1) = '8'
            then '0' || pg_catalog.regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')
          else pg_catalog.regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')
        end
      ) = v_phone
  ) then
    raise exception 'Nomor HP ini sudah terdaftar. Gunakan nomor HP lain atau login ke akun yang sudah ada.';
  end if;

  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.guard_customer_application_cancellation()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if auth.uid() is not null and not private.is_admin() then
    if new.status is distinct from 'cancelled'::application_status
       or old.status is distinct from 'approved'::application_status
       or new.cancellation_source is distinct from 'customer'
       or (to_jsonb(new) - 'status' - 'cancellation_source' - 'updated_at')
          is distinct from
          (to_jsonb(old) - 'status' - 'cancellation_source' - 'updated_at') then
      raise exception 'Pesanan hanya dapat dibatalkan saat status masih menunggu pembayaran.';
    end if;
  end if;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.guard_customer_cash_order_cancellation()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if auth.uid() is not null and not private.is_admin() then
    -- Allow the internal limit-release trigger to mark the cancelled order.
    if old.payment_status = 'cancelled'
       and new.payment_status = 'cancelled'
       and (to_jsonb(new) - 'paylater_limit_released' - 'updated_at')
           is not distinct from
           (to_jsonb(old) - 'paylater_limit_released' - 'updated_at') then
      return new;
    end if;

    if old.customer_id is distinct from auth.uid()
       or old.payment_status not in ('unpaid', 'pending', 'failed')
       or new.payment_status is distinct from 'cancelled'
       or new.shipping_status is distinct from 'Dibatalkan pelanggan'
       or (to_jsonb(new) - 'payment_status' - 'shipping_status' - 'updated_at')
          is distinct from
          (to_jsonb(old) - 'payment_status' - 'shipping_status' - 'updated_at') then
      raise exception 'Pesanan hanya dapat dibatalkan sendiri saat status masih menunggu pembayaran.';
    end if;
  end if;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_referral text;
begin
  v_referral := upper(btrim(coalesce(new.raw_user_meta_data->>'referral_code', '')));
  if v_referral = '' then
    raise exception 'Kode marketing wajib diisi.';
  end if;

  update public.marketing_referral_codes
  set used_count = used_count + 1
  where upper(code) = v_referral
    and is_active = true
    and used_count < application_limit
  returning code into v_referral;

  if not found then
    raise exception 'Kode marketing tidak valid atau kuota pengajuan telah habis.';
  end if;

  insert into public.profiles(id, full_name, phone, role, referred_by_code)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    coalesce(new.raw_user_meta_data->>'phone', ''),
    'customer',
    v_referral
  )
  on conflict(id) do nothing;

  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.is_customer_phone_registered(p_phone text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_phone text;
begin
  v_phone := pg_catalog.regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
  if pg_catalog.left(v_phone, 2) = '62' then
    v_phone := '0' || pg_catalog.substr(v_phone, 3);
  elsif pg_catalog.left(v_phone, 1) = '8' then
    v_phone := '0' || v_phone;
  end if;
  if v_phone = '' then
    return false;
  end if;
  return exists (
    select 1
    from public.profiles p
    where (
      case
        when pg_catalog.left(pg_catalog.regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 2) = '62'
          then '0' || pg_catalog.substr(pg_catalog.regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 3)
        when pg_catalog.left(pg_catalog.regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g'), 1) = '8'
          then '0' || pg_catalog.regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')
        else pg_catalog.regexp_replace(coalesce(p.phone, ''), '[^0-9]', '', 'g')
      end
    ) = v_phone
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.lock_customer_terms_acceptance()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if old.terms_accepted = true and new.terms_accepted = false then
    raise exception 'Persetujuan syarat dan ketentuan tidak dapat dibatalkan.';
  end if;
  if old.terms_accepted = false and new.terms_accepted = true then
    new.terms_accepted_at := coalesce(new.terms_accepted_at, pg_catalog.now());
  end if;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.prevent_duplicate_open_credit_application()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  perform pg_advisory_xact_lock(hashtextextended(new.customer_id::text, 0));

  if exists (
    select 1 from public.credit_applications ca
    where ca.customer_id = new.customer_id
      and ca.status in ('submitted', 'reviewing')
  ) then
    raise exception 'Masih ada pengajuan yang sedang diproses.';
  end if;

  if exists (
    select 1
    from public.credit_contracts cc
    join public.installments i on i.contract_id = cc.id
    join public.credit_applications ca on ca.id = cc.application_id
    where cc.customer_id = new.customer_id
      and ca.status <> 'cancelled'
      and i.amount_paid < i.amount_due
  ) then
    raise exception 'Pengajuan baru dapat dilakukan setelah seluruh cicilan lunas.';
  end if;

  if exists (
    select 1 from public.credit_applications ca
    where ca.customer_id = new.customer_id
      and ca.status = 'approved'
      and not exists (
        select 1 from public.credit_contracts cc
        where cc.application_id = ca.id
      )
  ) then
    raise exception 'Pengajuan yang disetujui masih menunggu proses pembayaran.';
  end if;

  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.protect_contract_financial_terms()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if not private.is_admin() then
    if row(
      new.application_id,new.customer_id,new.product_id,new.cash_price,new.down_payment,
      new.principal_after_dp,new.monthly_flat_interest,new.tenor_months,new.total_interest,
      new.total_payable,new.monthly_installment,new.approved_at,new.terms_snapshot
    ) is distinct from row(
      old.application_id,old.customer_id,old.product_id,old.cash_price,old.down_payment,
      old.principal_after_dp,old.monthly_flat_interest,old.tenor_months,old.total_interest,
      old.total_payable,old.monthly_installment,old.approved_at,old.terms_snapshot
    ) then
      raise exception 'Rincian kontrak tidak dapat diubah pelanggan.';
    end if;
    if old.contract_status <> 'pending_signature'
      or new.contract_status <> 'signed'
      or new.accepted_by <> auth.uid()
      or new.accepted_at is null
      or length(trim(coalesce(new.signed_name,''))) < 2 then
      raise exception 'Persetujuan kontrak tidak valid.';
    end if;
  end if;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.restore_paylater_limit_after_order_cancel()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if new.purchase_type='paylater'
     and new.payment_status in ('cancelled','refunded')
     and old.payment_status is distinct from new.payment_status
     and new.paylater_limit_released=false
     and new.limit_reserved_amount>0 then
    update public.paylater_accounts
      set used_limit=greatest(used_limit-new.limit_reserved_amount,0),updated_at=now()
      where customer_id=new.customer_id;
    update public.cash_purchase_orders
      set paylater_limit_released=true,updated_at=now()
      where id=new.id and paylater_limit_released=false;
  end if;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.touch_chat_conversation()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  update public.chat_conversations
  set last_message = left(new.message, 160),
      last_message_at = new.created_at
  where id = new.conversation_id;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.validate_marketing_referral_code(p_code text)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select exists (
    select 1
    from public.marketing_referral_codes c
    where upper(trim(c.code)) = upper(trim(coalesce(p_code, '')))
      and c.is_active = true
      and c.used_count < c.application_limit
  );
$function$;

CREATE OR REPLACE FUNCTION public.validate_refund_request()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_customer_id uuid;
  v_shipping_status text;
  v_order_number text;
  v_order_status text;
begin
  if tg_op = 'INSERT' then
    if new.customer_id is distinct from auth.uid() then
      raise exception 'Pengajuan refund hanya dapat dibuat oleh pemilik pesanan.';
    end if;

    if new.order_type = 'credit' then
      select customer_id, shipping_status, order_number, status::text
        into v_customer_id, v_shipping_status, v_order_number, v_order_status
      from public.credit_applications
      where id = new.order_id;
      if not found or v_customer_id <> auth.uid() then
        raise exception 'Pesanan kredit tidak ditemukan atau bukan milik Anda.';
      end if;
      if v_shipping_status <> 'Di proses' or v_order_status <> 'approved' then
        raise exception 'Refund hanya dapat diajukan untuk pesanan yang disetujui dan masih dalam proses, sebelum dikirim.';
      end if;
    elsif new.order_type = 'cash' then
      select customer_id, shipping_status, order_number, payment_status
        into v_customer_id, v_shipping_status, v_order_number, v_order_status
      from public.cash_purchase_orders
      where id = new.order_id;
      if not found or v_customer_id <> auth.uid() then
        raise exception 'Pesanan tunai tidak ditemukan atau bukan milik Anda.';
      end if;
      if v_shipping_status <> 'Di proses' or v_order_status <> 'paid' then
        raise exception 'Refund hanya dapat diajukan untuk pesanan tunai yang sudah dibayar dan masih dalam proses, sebelum dikirim.';
      end if;
    end if;

    new.order_number := coalesce(nullif(new.order_number, ''), v_order_number, '');
    new.status := 'submitted';
  else
    new.updated_at := now();
    if new.customer_id is distinct from old.customer_id
       or new.order_type is distinct from old.order_type
       or new.order_id is distinct from old.order_id
       or new.identity_name is distinct from old.identity_name
       or new.bank_name is distinct from old.bank_name
       or new.account_number is distinct from old.account_number
       or new.reason is distinct from old.reason then
      raise exception 'Data pengajuan refund tidak boleh diubah setelah dikirim.';
    end if;
  end if;
  return new;
end;
$function$;

REVOKE ALL ON FUNCTION private.create_customer_application_notification() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION private.create_down_payment_notification() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION private.is_admin() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION assign_credit_application_order_number() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION assign_profile_referral_code() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION cancel_paylater_purchase_order(uuid,uuid) FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION complete_cash_purchase_tipzy_payment(uuid,timestamp with time zone,numeric) FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION complete_dana_payment(uuid,timestamp with time zone) FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION complete_doku_payment(uuid,timestamp with time zone) FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION complete_mutasiku_payment(uuid,timestamp with time zone,numeric) FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION complete_tipzy_payment(uuid,timestamp with time zone,numeric) FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION create_paylater_purchase_order(uuid,uuid,uuid,text,integer,jsonb) FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION customer_cancel_unpaid_credit_application(uuid) FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION enforce_unique_profile_phone() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION guard_customer_application_cancellation() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION guard_customer_cash_order_cancellation() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION handle_new_user() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION is_customer_phone_registered(text) FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION lock_customer_terms_acceptance() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION prevent_duplicate_open_credit_application() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION protect_contract_financial_terms() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION restore_paylater_limit_after_order_cancel() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION touch_chat_conversation() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION validate_marketing_referral_code(text) FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION validate_refund_request() FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION assign_credit_application_order_number() TO PUBLIC;

GRANT EXECUTE ON FUNCTION assign_credit_application_order_number() TO anon;

GRANT EXECUTE ON FUNCTION assign_credit_application_order_number() TO authenticated;

GRANT EXECUTE ON FUNCTION assign_credit_application_order_number() TO service_role;

GRANT EXECUTE ON FUNCTION assign_profile_referral_code() TO PUBLIC;

GRANT EXECUTE ON FUNCTION assign_profile_referral_code() TO anon;

GRANT EXECUTE ON FUNCTION assign_profile_referral_code() TO authenticated;

GRANT EXECUTE ON FUNCTION assign_profile_referral_code() TO service_role;

GRANT EXECUTE ON FUNCTION cancel_paylater_purchase_order(uuid,uuid) TO service_role;

GRANT EXECUTE ON FUNCTION complete_cash_purchase_tipzy_payment(uuid,timestamp with time zone,numeric) TO service_role;

GRANT EXECUTE ON FUNCTION complete_dana_payment(uuid,timestamp with time zone) TO service_role;

GRANT EXECUTE ON FUNCTION complete_doku_payment(uuid,timestamp with time zone) TO service_role;

GRANT EXECUTE ON FUNCTION complete_mutasiku_payment(uuid,timestamp with time zone,numeric) TO PUBLIC;

GRANT EXECUTE ON FUNCTION complete_mutasiku_payment(uuid,timestamp with time zone,numeric) TO anon;

GRANT EXECUTE ON FUNCTION complete_mutasiku_payment(uuid,timestamp with time zone,numeric) TO authenticated;

GRANT EXECUTE ON FUNCTION complete_mutasiku_payment(uuid,timestamp with time zone,numeric) TO service_role;

GRANT EXECUTE ON FUNCTION complete_tipzy_payment(uuid,timestamp with time zone,numeric) TO service_role;

GRANT EXECUTE ON FUNCTION create_paylater_purchase_order(uuid,uuid,uuid,text,integer,jsonb) TO service_role;

GRANT EXECUTE ON FUNCTION customer_cancel_unpaid_credit_application(uuid) TO anon;

GRANT EXECUTE ON FUNCTION customer_cancel_unpaid_credit_application(uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION customer_cancel_unpaid_credit_application(uuid) TO service_role;

GRANT EXECUTE ON FUNCTION enforce_unique_profile_phone() TO service_role;

GRANT EXECUTE ON FUNCTION guard_customer_application_cancellation() TO PUBLIC;

GRANT EXECUTE ON FUNCTION guard_customer_application_cancellation() TO anon;

GRANT EXECUTE ON FUNCTION guard_customer_application_cancellation() TO authenticated;

GRANT EXECUTE ON FUNCTION guard_customer_application_cancellation() TO service_role;

GRANT EXECUTE ON FUNCTION guard_customer_cash_order_cancellation() TO PUBLIC;

GRANT EXECUTE ON FUNCTION guard_customer_cash_order_cancellation() TO anon;

GRANT EXECUTE ON FUNCTION guard_customer_cash_order_cancellation() TO authenticated;

GRANT EXECUTE ON FUNCTION guard_customer_cash_order_cancellation() TO service_role;

GRANT EXECUTE ON FUNCTION handle_new_user() TO service_role;

GRANT EXECUTE ON FUNCTION is_customer_phone_registered(text) TO anon;

GRANT EXECUTE ON FUNCTION is_customer_phone_registered(text) TO authenticated;

GRANT EXECUTE ON FUNCTION is_customer_phone_registered(text) TO service_role;

GRANT EXECUTE ON FUNCTION lock_customer_terms_acceptance() TO PUBLIC;

GRANT EXECUTE ON FUNCTION lock_customer_terms_acceptance() TO anon;

GRANT EXECUTE ON FUNCTION lock_customer_terms_acceptance() TO authenticated;

GRANT EXECUTE ON FUNCTION lock_customer_terms_acceptance() TO service_role;

GRANT EXECUTE ON FUNCTION prevent_duplicate_open_credit_application() TO PUBLIC;

GRANT EXECUTE ON FUNCTION prevent_duplicate_open_credit_application() TO anon;

GRANT EXECUTE ON FUNCTION prevent_duplicate_open_credit_application() TO authenticated;

GRANT EXECUTE ON FUNCTION prevent_duplicate_open_credit_application() TO service_role;

GRANT EXECUTE ON FUNCTION private.is_admin() TO authenticated;

GRANT EXECUTE ON FUNCTION private.is_admin() TO service_role;

GRANT EXECUTE ON FUNCTION protect_contract_financial_terms() TO PUBLIC;

GRANT EXECUTE ON FUNCTION protect_contract_financial_terms() TO anon;

GRANT EXECUTE ON FUNCTION protect_contract_financial_terms() TO authenticated;

GRANT EXECUTE ON FUNCTION protect_contract_financial_terms() TO service_role;

GRANT EXECUTE ON FUNCTION restore_paylater_limit_after_order_cancel() TO service_role;

GRANT EXECUTE ON FUNCTION touch_chat_conversation() TO PUBLIC;

GRANT EXECUTE ON FUNCTION touch_chat_conversation() TO anon;

GRANT EXECUTE ON FUNCTION touch_chat_conversation() TO authenticated;

GRANT EXECUTE ON FUNCTION touch_chat_conversation() TO service_role;

GRANT EXECUTE ON FUNCTION validate_marketing_referral_code(text) TO anon;

GRANT EXECUTE ON FUNCTION validate_marketing_referral_code(text) TO authenticated;

GRANT EXECUTE ON FUNCTION validate_marketing_referral_code(text) TO service_role;

GRANT EXECUTE ON FUNCTION validate_refund_request() TO PUBLIC;

GRANT EXECUTE ON FUNCTION validate_refund_request() TO anon;

GRANT EXECUTE ON FUNCTION validate_refund_request() TO authenticated;

GRANT EXECUTE ON FUNCTION validate_refund_request() TO service_role;

CREATE TRIGGER guard_customer_cash_order_cancellation BEFORE UPDATE ON public.cash_purchase_orders FOR EACH ROW EXECUTE FUNCTION guard_customer_cash_order_cancellation();

CREATE TRIGGER trg_restore_paylater_limit_after_order_cancel AFTER UPDATE OF payment_status ON public.cash_purchase_orders FOR EACH ROW EXECUTE FUNCTION restore_paylater_limit_after_order_cancel();

CREATE TRIGGER chat_message_touch_conversation AFTER INSERT ON public.chat_messages FOR EACH ROW EXECUTE FUNCTION touch_chat_conversation();

CREATE TRIGGER customer_application_notifications_insert AFTER INSERT ON public.credit_applications FOR EACH ROW EXECUTE FUNCTION private.create_customer_application_notification();

CREATE TRIGGER customer_application_notifications_update AFTER UPDATE OF status, shipping_status ON public.credit_applications FOR EACH ROW EXECUTE FUNCTION private.create_customer_application_notification();

CREATE TRIGGER guard_customer_application_cancellation BEFORE UPDATE ON public.credit_applications FOR EACH ROW EXECUTE FUNCTION guard_customer_application_cancellation();

CREATE TRIGGER set_credit_application_order_number BEFORE INSERT OR UPDATE OF order_number ON public.credit_applications FOR EACH ROW EXECUTE FUNCTION assign_credit_application_order_number();

CREATE TRIGGER protect_contract_financial_terms BEFORE UPDATE ON public.credit_contracts FOR EACH ROW EXECUTE FUNCTION protect_contract_financial_terms();

CREATE TRIGGER down_payment_customer_notifications AFTER UPDATE OF status ON public.down_payment_submissions FOR EACH ROW EXECUTE FUNCTION private.create_down_payment_notification();

CREATE TRIGGER enforce_unique_profile_phone_trigger BEFORE INSERT OR UPDATE OF phone ON public.profiles FOR EACH ROW EXECUTE FUNCTION enforce_unique_profile_phone();

CREATE TRIGGER lock_customer_terms_acceptance_trigger BEFORE UPDATE OF terms_accepted ON public.profiles FOR EACH ROW EXECUTE FUNCTION lock_customer_terms_acceptance();

CREATE TRIGGER profiles_assign_referral_code BEFORE INSERT ON public.profiles FOR EACH ROW EXECUTE FUNCTION assign_profile_referral_code();

CREATE TRIGGER validate_refund_request_trigger BEFORE INSERT OR UPDATE ON public.refund_requests FOR EACH ROW EXECUTE FUNCTION validate_refund_request();

CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

CREATE POLICY "account suspensions admin delete" ON public."account_suspensions" AS PERMISSIVE FOR DELETE TO authenticated USING (private.is_admin());

CREATE POLICY "account suspensions admin insert" ON public."account_suspensions" AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((private.is_admin() AND (created_by = ( SELECT auth.uid() AS uid))));

CREATE POLICY "account suspensions read self or admin" ON public."account_suspensions" AS PERMISSIVE FOR SELECT TO authenticated USING (((user_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

CREATE POLICY "Admins manage cash orders" ON public."cash_purchase_orders" AS PERMISSIVE FOR ALL TO authenticated USING ((EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.role = 'admin'::app_role))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.role = 'admin'::app_role)))));

CREATE POLICY "Customers cancel own unpaid cash orders" ON public."cash_purchase_orders" AS PERMISSIVE FOR UPDATE TO authenticated USING (((customer_id = ( SELECT auth.uid() AS uid)) AND (payment_status = ANY (ARRAY['unpaid'::text, 'pending'::text, 'failed'::text])))) WITH CHECK (((customer_id = ( SELECT auth.uid() AS uid)) AND (payment_status = 'cancelled'::text) AND (shipping_status = 'Dibatalkan pelanggan'::text)));

CREATE POLICY "Customers read own cash orders" ON public."cash_purchase_orders" AS PERMISSIVE FOR SELECT TO authenticated USING ((customer_id = ( SELECT auth.uid() AS uid)));

CREATE POLICY "Admins manage cash purchase payment transactions" ON public."cash_purchase_payment_transactions" AS PERMISSIVE FOR ALL TO authenticated USING ((EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.role = 'admin'::app_role))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.role = 'admin'::app_role)))));

CREATE POLICY "Customers read own cash purchase payment transactions" ON public."cash_purchase_payment_transactions" AS PERMISSIVE FOR SELECT TO authenticated USING ((customer_id = ( SELECT auth.uid() AS uid)));

CREATE POLICY "chat_conversations_admin_update" ON public."chat_conversations" AS PERMISSIVE FOR UPDATE TO authenticated USING ((EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = auth.uid()) AND (p.role = 'admin'::app_role))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = auth.uid()) AND (p.role = 'admin'::app_role)))));

CREATE POLICY "chat_conversations_customer_create" ON public."chat_conversations" AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((customer_id = auth.uid()) AND (EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = auth.uid()) AND (p.role = 'customer'::app_role))))));

CREATE POLICY "chat_conversations_read_participants" ON public."chat_conversations" AS PERMISSIVE FOR SELECT TO authenticated USING (((customer_id = auth.uid()) OR (EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = auth.uid()) AND (p.role = 'admin'::app_role))))));

CREATE POLICY "chat_messages_participants_send" ON public."chat_messages" AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((sender_id = auth.uid()) AND (EXISTS ( SELECT 1
   FROM chat_conversations c
  WHERE ((c.id = chat_messages.conversation_id) AND (((c.customer_id = auth.uid()) AND (chat_messages.sender_role = 'customer'::text) AND (EXISTS ( SELECT 1
           FROM profiles p
          WHERE ((p.id = auth.uid()) AND (p.role = 'customer'::app_role))))) OR ((chat_messages.sender_role = 'admin'::text) AND (EXISTS ( SELECT 1
           FROM profiles p
          WHERE ((p.id = auth.uid()) AND (p.role = 'admin'::app_role)))))))))));

CREATE POLICY "chat_messages_read_participants" ON public."chat_messages" AS PERMISSIVE FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM chat_conversations c
  WHERE ((c.id = chat_messages.conversation_id) AND ((c.customer_id = auth.uid()) OR (EXISTS ( SELECT 1
           FROM profiles p
          WHERE ((p.id = auth.uid()) AND (p.role = 'admin'::app_role)))))))));

CREATE POLICY "admin manages applications" ON public."credit_applications" AS PERMISSIVE FOR UPDATE TO authenticated USING (private.is_admin()) WITH CHECK (private.is_admin());

CREATE POLICY "customer cancels approved unpaid application" ON public."credit_applications" AS PERMISSIVE FOR UPDATE TO authenticated USING (((customer_id = ( SELECT auth.uid() AS uid)) AND (status = 'approved'::application_status))) WITH CHECK (((customer_id = ( SELECT auth.uid() AS uid)) AND (status = 'cancelled'::application_status) AND (cancellation_source = 'customer'::text)));

CREATE POLICY "customer reads own applications" ON public."credit_applications" AS PERMISSIVE FOR SELECT TO authenticated USING (((customer_id = auth.uid()) OR private.is_admin()));

CREATE POLICY "customer submits own applications" ON public."credit_applications" AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((customer_id = auth.uid()) AND (status = 'submitted'::application_status)));

CREATE POLICY "admin manages contracts" ON public."credit_contracts" AS PERMISSIVE FOR ALL TO authenticated USING (private.is_admin()) WITH CHECK (private.is_admin());

CREATE POLICY "contracts customer or admin read" ON public."credit_contracts" AS PERMISSIVE FOR SELECT TO authenticated USING (((customer_id = auth.uid()) OR private.is_admin()));

CREATE POLICY "customer signs own pending contract" ON public."credit_contracts" AS PERMISSIVE FOR UPDATE TO authenticated USING (((customer_id = ( SELECT auth.uid() AS uid)) AND (contract_status = 'pending_signature'::text))) WITH CHECK (((customer_id = ( SELECT auth.uid() AS uid)) AND (contract_status = 'signed'::text) AND (accepted_by = ( SELECT auth.uid() AS uid)) AND (accepted_at IS NOT NULL) AND (length(TRIM(BOTH FROM COALESCE(signed_name, ''::text))) > 1)));

CREATE POLICY "Customers manage own addresses" ON public."customer_addresses" AS PERMISSIVE FOR ALL TO authenticated USING ((( SELECT auth.uid() AS uid) = customer_id)) WITH CHECK ((( SELECT auth.uid() AS uid) = customer_id));

CREATE POLICY "admins send customer notifications" ON public."customer_notifications" AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (private.is_admin());

CREATE POLICY "customers mark own notifications read" ON public."customer_notifications" AS PERMISSIVE FOR UPDATE TO authenticated USING ((customer_id = ( SELECT auth.uid() AS uid))) WITH CHECK ((customer_id = ( SELECT auth.uid() AS uid)));

CREATE POLICY "customers read own notifications and admins read all" ON public."customer_notifications" AS PERMISSIVE FOR SELECT TO authenticated USING (((customer_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

CREATE POLICY "admins update customer verifications" ON public."customer_verifications" AS PERMISSIVE FOR UPDATE TO authenticated USING (( SELECT private.is_admin() AS is_admin)) WITH CHECK (( SELECT private.is_admin() AS is_admin));

CREATE POLICY "customers read own verification" ON public."customer_verifications" AS PERMISSIVE FOR SELECT TO authenticated USING (((customer_id = ( SELECT auth.uid() AS uid)) OR ( SELECT private.is_admin() AS is_admin)));

CREATE POLICY "customers submit own verification" ON public."customer_verifications" AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((customer_id = ( SELECT auth.uid() AS uid)) AND (status = 'pending'::text)));

CREATE POLICY "customers update own rejected verification" ON public."customer_verifications" AS PERMISSIVE FOR UPDATE TO authenticated USING (((customer_id = ( SELECT auth.uid() AS uid)) AND (status = 'rejected'::text))) WITH CHECK (((customer_id = ( SELECT auth.uid() AS uid)) AND (status = 'pending'::text)));

CREATE POLICY "Users manage their own push tokens" ON public."device_push_tokens" AS PERMISSIVE FOR ALL TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id)) WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));

CREATE POLICY "Customers can view their own DOKU transactions" ON public."doku_payment_transactions" AS PERMISSIVE FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = customer_id));

CREATE POLICY "admin deletes down payment submissions" ON public."down_payment_submissions" AS PERMISSIVE FOR DELETE TO authenticated USING (private.is_admin());

CREATE POLICY "admin verifies down payment" ON public."down_payment_submissions" AS PERMISSIVE FOR UPDATE TO authenticated USING (private.is_admin()) WITH CHECK (private.is_admin());

CREATE POLICY "customer or admin reads down payment" ON public."down_payment_submissions" AS PERMISSIVE FOR SELECT TO authenticated USING (((customer_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

CREATE POLICY "customer submits own down payment" ON public."down_payment_submissions" AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((customer_id = ( SELECT auth.uid() AS uid)) AND (status = 'pending_review'::text) AND (verified_by IS NULL) AND (verified_at IS NULL) AND (EXISTS ( SELECT 1
   FROM credit_applications a
  WHERE ((a.id = down_payment_submissions.application_id) AND (a.customer_id = ( SELECT auth.uid() AS uid)) AND (a.status = 'approved'::application_status))))));

CREATE POLICY "customers_read_own_fintar_transactions" ON public."fintar_gateway_transactions" AS PERMISSIVE FOR SELECT TO authenticated USING ((customer_id = ( SELECT auth.uid() AS uid)));

CREATE POLICY "admin manages installments" ON public."installments" AS PERMISSIVE FOR ALL TO authenticated USING (private.is_admin()) WITH CHECK (private.is_admin());

CREATE POLICY "installments customer or admin read" ON public."installments" AS PERMISSIVE FOR SELECT TO authenticated USING ((private.is_admin() OR (EXISTS ( SELECT 1
   FROM credit_contracts c
  WHERE ((c.id = installments.contract_id) AND (c.customer_id = auth.uid()))))));

CREATE POLICY "Admins can view marketing referral codes" ON public."marketing_referral_codes" AS PERMISSIVE FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.role = 'admin'::app_role)))));

CREATE POLICY "Public can validate marketing referral codes" ON public."marketing_referral_codes" AS PERMISSIVE FOR SELECT TO anon USING (true);

CREATE POLICY "admin manages merchant stores" ON public."merchant_stores" AS PERMISSIVE FOR ALL TO public USING (private.is_admin()) WITH CHECK (private.is_admin());

CREATE POLICY "public can read active merchant stores" ON public."merchant_stores" AS PERMISSIVE FOR SELECT TO public USING ((is_active = true));

CREATE POLICY "Customers can view their own Mutasiku transactions" ON public."mutasiku_payment_transactions" AS PERMISSIVE FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = customer_id));

CREATE POLICY "admins insert paylater accounts" ON public."paylater_accounts" AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (( SELECT private.is_admin() AS is_admin));

CREATE POLICY "admins update paylater accounts" ON public."paylater_accounts" AS PERMISSIVE FOR UPDATE TO authenticated USING (( SELECT private.is_admin() AS is_admin)) WITH CHECK (( SELECT private.is_admin() AS is_admin));

CREATE POLICY "paylater accounts read own or admin" ON public."paylater_accounts" AS PERMISSIVE FOR SELECT TO authenticated USING (((customer_id = ( SELECT auth.uid() AS uid)) OR ( SELECT private.is_admin() AS is_admin)));

CREATE POLICY "admin manages payment methods" ON public."payment_methods" AS PERMISSIVE FOR ALL TO authenticated USING (private.is_admin()) WITH CHECK (private.is_admin());

CREATE POLICY "customers read active payment methods" ON public."payment_methods" AS PERMISSIVE FOR SELECT TO authenticated USING (((is_active = true) OR private.is_admin()));

CREATE POLICY "admin verifies payments" ON public."payments" AS PERMISSIVE FOR UPDATE TO authenticated USING (private.is_admin()) WITH CHECK (private.is_admin());

CREATE POLICY "customer submits own payment" ON public."payments" AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((customer_id = auth.uid()) AND (status = 'pending'::payment_status) AND (verified_by IS NULL) AND (verified_at IS NULL) AND (EXISTS ( SELECT 1
   FROM (installments i
     JOIN credit_contracts c ON ((c.id = i.contract_id)))
  WHERE ((i.id = payments.installment_id) AND (c.customer_id = auth.uid()))))));

CREATE POLICY "payments customer or admin read" ON public."payments" AS PERMISSIVE FOR SELECT TO authenticated USING (((customer_id = auth.uid()) OR private.is_admin()));

CREATE POLICY "customer adds own document reference" ON public."private_documents" AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((customer_id = auth.uid()) AND ((application_id IS NULL) OR (EXISTS ( SELECT 1
   FROM credit_applications a
  WHERE ((a.id = private_documents.application_id) AND (a.customer_id = auth.uid())))))));

CREATE POLICY "documents owner or admin" ON public."private_documents" AS PERMISSIVE FOR SELECT TO authenticated USING (((customer_id = auth.uid()) OR private.is_admin()));

CREATE POLICY "Admins manage product variants" ON public."product_variants" AS PERMISSIVE FOR ALL TO authenticated USING ((EXISTS ( SELECT 1
   FROM profiles pr
  WHERE ((pr.id = ( SELECT auth.uid() AS uid)) AND (pr.role = 'admin'::app_role))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM profiles pr
  WHERE ((pr.id = ( SELECT auth.uid() AS uid)) AND (pr.role = 'admin'::app_role)))));

CREATE POLICY "Customers read active product variants" ON public."product_variants" AS PERMISSIVE FOR SELECT TO authenticated USING (((is_active = true) AND (EXISTS ( SELECT 1
   FROM products p
  WHERE ((p.id = product_variants.product_id) AND (p.is_active = true))))));

CREATE POLICY "admin manages products" ON public."products" AS PERMISSIVE FOR ALL TO authenticated USING (private.is_admin()) WITH CHECK (private.is_admin());

CREATE POLICY "public can view active products" ON public."products" AS PERMISSIVE FOR SELECT TO anon USING ((is_active = true));

CREATE POLICY "signed-in can view active products or admins all" ON public."products" AS PERMISSIVE FOR SELECT TO authenticated USING (((is_active = true) OR private.is_admin()));

CREATE POLICY "profiles read self or admin" ON public."profiles" AS PERMISSIVE FOR SELECT TO authenticated USING (((id = auth.uid()) OR private.is_admin()));

CREATE POLICY "profiles update self or admin" ON public."profiles" AS PERMISSIVE FOR UPDATE TO authenticated USING (((id = auth.uid()) OR private.is_admin())) WITH CHECK ((((id = auth.uid()) AND (role = 'customer'::app_role)) OR private.is_admin()));

CREATE POLICY "Admins can update refund requests" ON public."refund_requests" AS PERMISSIVE FOR UPDATE TO authenticated USING ((EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.role = 'admin'::app_role))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.role = 'admin'::app_role)))));

CREATE POLICY "Customers and admins can view refund requests" ON public."refund_requests" AS PERMISSIVE FOR SELECT TO authenticated USING (((customer_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.role = 'admin'::app_role))))));

CREATE POLICY "Customers can submit own refund requests" ON public."refund_requests" AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((customer_id = ( SELECT auth.uid() AS uid)));

CREATE POLICY "Customers can view own Tipzy transactions" ON public."tipzy_payment_transactions" AS PERMISSIVE FOR SELECT TO authenticated USING ((customer_id = ( SELECT auth.uid() AS uid)));

INSERT INTO storage.buckets (id,name,public,file_size_limit,allowed_mime_types) VALUES ('private-documents','private-documents',false,5242880,ARRAY['image/jpeg','image/png']::text[]) ON CONFLICT (id) DO UPDATE SET name=EXCLUDED.name,public=EXCLUDED.public,file_size_limit=EXCLUDED.file_size_limit,allowed_mime_types=EXCLUDED.allowed_mime_types;

INSERT INTO storage.buckets (id,name,public,file_size_limit,allowed_mime_types) VALUES ('product-images','product-images',true,5242880,ARRAY['image/jpeg','image/png','image/webp']::text[]) ON CONFLICT (id) DO UPDATE SET name=EXCLUDED.name,public=EXCLUDED.public,file_size_limit=EXCLUDED.file_size_limit,allowed_mime_types=EXCLUDED.allowed_mime_types;

INSERT INTO storage.buckets (id,name,public,file_size_limit,allowed_mime_types) VALUES ('profile-photos','profile-photos',true,NULL,NULL) ON CONFLICT (id) DO UPDATE SET name=EXCLUDED.name,public=EXCLUDED.public,file_size_limit=EXCLUDED.file_size_limit,allowed_mime_types=EXCLUDED.allowed_mime_types;

CREATE POLICY "Profile photos are publicly viewable" ON storage.objects AS PERMISSIVE FOR SELECT TO public USING ((bucket_id = 'profile-photos'::text));

CREATE POLICY "Users delete own profile photo" ON storage.objects AS PERMISSIVE FOR DELETE TO authenticated USING (((bucket_id = 'profile-photos'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));

CREATE POLICY "Users update own profile photo" ON storage.objects AS PERMISSIVE FOR UPDATE TO authenticated USING (((bucket_id = 'profile-photos'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text))) WITH CHECK (((bucket_id = 'profile-photos'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));

CREATE POLICY "Users upload own profile photo" ON storage.objects AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((bucket_id = 'profile-photos'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));

CREATE POLICY "admin deletes product images" ON storage.objects AS PERMISSIVE FOR DELETE TO authenticated USING (((bucket_id = 'product-images'::text) AND private.is_admin()));

CREATE POLICY "admin updates product images" ON storage.objects AS PERMISSIVE FOR UPDATE TO authenticated USING (((bucket_id = 'product-images'::text) AND private.is_admin())) WITH CHECK (((bucket_id = 'product-images'::text) AND private.is_admin()));

CREATE POLICY "admin uploads product images" ON storage.objects AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((bucket_id = 'product-images'::text) AND private.is_admin()));

CREATE POLICY "customer deletes own private documents or admin manages all" ON storage.objects AS PERMISSIVE FOR DELETE TO authenticated USING (((bucket_id = 'private-documents'::text) AND (((storage.foldername(name))[1] = (auth.uid())::text) OR private.is_admin())));

CREATE POLICY "customer reads own private documents or admin reads all" ON storage.objects AS PERMISSIVE FOR SELECT TO authenticated USING (((bucket_id = 'private-documents'::text) AND (((storage.foldername(name))[1] = (auth.uid())::text) OR private.is_admin())));

CREATE POLICY "customer uploads own private documents" ON storage.objects AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((bucket_id = 'private-documents'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));