ALTER TABLE payments
    DROP CONSTRAINT IF EXISTS payments_amount_check;

ALTER TABLE payments
    ADD CONSTRAINT payments_amount_check CHECK (amount > 0);

ALTER TABLE voucher_codes
    DROP COLUMN IF EXISTS applies_to_all_plans,
    DROP COLUMN IF EXISTS discount_percent;
