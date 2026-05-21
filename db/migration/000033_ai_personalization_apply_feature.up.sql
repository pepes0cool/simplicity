INSERT INTO subscription_features (machine_name, display_name, description)
VALUES (
    'ai_personalization_apply',
    'AI personalization apply',
    'Allow members to apply AI Coach personalization recommendations directly to their plan.'
)
ON CONFLICT (machine_name) DO NOTHING;

UPDATE plans
SET features = array_append(features, 'ai_personalization_apply')
WHERE is_active = true
  AND (
      cardinality(features) > 0
      OR billing_cycle IN ('MONTHLY', 'YEARLY', 'LIFETIME')
  )
  AND NOT ('ai_personalization_apply' = ANY(features));
