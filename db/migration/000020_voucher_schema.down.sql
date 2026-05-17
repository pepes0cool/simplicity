DROP INDEX IF EXISTS idx_feature_credit_grants_voucher_redemption_id;
DROP INDEX IF EXISTS idx_feature_entitlement_grants_voucher_redemption_id;

ALTER TABLE feature_credit_grants
    DROP COLUMN IF EXISTS voucher_redemption_id;

ALTER TABLE feature_entitlement_grants
    DROP COLUMN IF EXISTS voucher_redemption_id;

DROP INDEX IF EXISTS idx_voucher_redemptions_voucher_user;
DROP INDEX IF EXISTS idx_voucher_redemptions_voucher_id;
DROP INDEX IF EXISTS idx_voucher_codes_active_window;

DROP TABLE IF EXISTS voucher_redemptions;
DROP TABLE IF EXISTS voucher_codes;

DROP TYPE IF EXISTS voucher_type;
