ALTER TYPE subscription_status ADD VALUE IF NOT EXISTS 'PENDING';
ALTER TABLE payments ADD COLUMN IF NOT EXISTS gateway_transaction_id varchar;
