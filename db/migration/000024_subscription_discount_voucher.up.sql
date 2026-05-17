ALTER TYPE voucher_type ADD VALUE IF NOT EXISTS 'SUBSCRIPTION_DISCOUNT';

ALTER TABLE voucher_codes
    ADD COLUMN IF NOT EXISTS discount_percent integer CHECK (discount_percent IS NULL OR (discount_percent >= 1 AND discount_percent <= 100));

ALTER TABLE voucher_codes
    ADD COLUMN IF NOT EXISTS applies_to_all_plans boolean NOT NULL DEFAULT false;

ALTER TABLE payments
    DROP CONSTRAINT IF EXISTS payments_amount_check;

ALTER TABLE payments
    ADD CONSTRAINT payments_amount_check CHECK (amount >= 0);
