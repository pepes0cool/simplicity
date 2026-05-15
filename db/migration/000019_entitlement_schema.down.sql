DELETE FROM subscription_features
WHERE machine_name IN (
    'ai_form_check',
    'ai_form_check_history',
    'ai_plan_generation',
    'ai_meal_generation',
    'premium_ai_priority'
);

DROP INDEX IF EXISTS idx_feature_credit_grants_active_window;
DROP INDEX IF EXISTS idx_feature_credit_grants_user_feature;
DROP INDEX IF EXISTS idx_feature_entitlement_grants_active_window;
DROP INDEX IF EXISTS idx_feature_entitlement_grants_user_feature;

DROP TABLE IF EXISTS feature_credit_grants;
DROP TABLE IF EXISTS feature_entitlement_grants;

DROP TYPE IF EXISTS entitlement_source_type;
