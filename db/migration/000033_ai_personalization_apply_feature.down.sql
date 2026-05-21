UPDATE plans
SET features = array_remove(features, 'ai_personalization_apply')
WHERE 'ai_personalization_apply' = ANY(features);

DELETE FROM subscription_features
WHERE machine_name = 'ai_personalization_apply';
