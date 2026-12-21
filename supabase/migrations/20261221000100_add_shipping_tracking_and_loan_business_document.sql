ALTER TABLE public.cash_loan_applications
  ADD COLUMN IF NOT EXISTS business_document_path text;

CREATE TABLE IF NOT EXISTS public.credit_application_shipping_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  application_id uuid NOT NULL REFERENCES public.credit_applications(id) ON DELETE CASCADE,
  status text NOT NULL,
  occurred_at timestamptz NOT NULL DEFAULT now(),
  created_by uuid REFERENCES auth.users(id),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS credit_application_shipping_events_application_time_idx
  ON public.credit_application_shipping_events(application_id, occurred_at);

ALTER TABLE public.credit_application_shipping_events ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT ON public.credit_application_shipping_events TO authenticated;

DROP POLICY IF EXISTS "Admins record shipping events" ON public.credit_application_shipping_events;
CREATE POLICY "Admins record shipping events"
  ON public.credit_application_shipping_events
  FOR INSERT TO authenticated
  WITH CHECK (private.is_admin() AND created_by = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Customers and admins read shipping events" ON public.credit_application_shipping_events;
CREATE POLICY "Customers and admins read shipping events"
  ON public.credit_application_shipping_events
  FOR SELECT TO authenticated
  USING (
    private.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.credit_applications a
      WHERE a.id = credit_application_shipping_events.application_id
        AND a.customer_id = (SELECT auth.uid())
    )
  );
