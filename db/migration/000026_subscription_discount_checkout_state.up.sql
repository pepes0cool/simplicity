DO $$
BEGIN
    CREATE TYPE voucher_redemption_status AS ENUM (
        'PENDING',
        'COMPLETED',
        'CANCELED'
    );
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE voucher_redemptions
    ADD COLUMN IF NOT EXISTS status voucher_redemption_status NOT NULL DEFAULT 'COMPLETED',
    ADD COLUMN IF NOT EXISTS payment_id integer REFERENCES payments(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_voucher_redemptions_payment_id
    ON voucher_redemptions(payment_id);

CREATE INDEX IF NOT EXISTS idx_voucher_redemptions_status
    ON voucher_redemptions(voucher_id, status);

ALTER TABLE payments
    ADD COLUMN IF NOT EXISTS voucher_id BIGINT REFERENCES voucher_codes(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS catalog_amount float NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS discount_amount float NOT NULL DEFAULT 0 CHECK (discount_amount >= 0),
    ADD COLUMN IF NOT EXISTS discount_percent integer NOT NULL DEFAULT 0 CHECK (discount_percent >= 0 AND discount_percent <= 100);

UPDATE payments
SET catalog_amount = amount
WHERE catalog_amount = 0;
