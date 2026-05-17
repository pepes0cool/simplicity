ALTER TABLE payments
    DROP COLUMN IF EXISTS discount_percent,
    DROP COLUMN IF EXISTS discount_amount,
    DROP COLUMN IF EXISTS catalog_amount,
    DROP COLUMN IF EXISTS voucher_id;

DROP INDEX IF EXISTS idx_voucher_redemptions_status;
DROP INDEX IF EXISTS idx_voucher_redemptions_payment_id;

ALTER TABLE voucher_redemptions
    DROP COLUMN IF EXISTS payment_id,
    DROP COLUMN IF EXISTS status;

DROP TYPE IF EXISTS voucher_redemption_status;
