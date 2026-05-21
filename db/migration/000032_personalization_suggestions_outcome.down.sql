ALTER TABLE personalization_suggestions
    DROP CONSTRAINT IF EXISTS personalization_suggestions_suggestion_type_check;

ALTER TABLE personalization_suggestions
    ADD CONSTRAINT personalization_suggestions_suggestion_type_check
    CHECK (suggestion_type IN ('macro_adjustment', 'workout_adjustment'));

ALTER TABLE personalization_suggestions
    DROP CONSTRAINT IF EXISTS personalization_suggestions_status_check;

ALTER TABLE personalization_suggestions
    ADD CONSTRAINT personalization_suggestions_status_check
    CHECK (status IN ('pending', 'accepted', 'rejected'));

ALTER TABLE personalization_suggestions
    DROP COLUMN IF EXISTS updated_at,
    DROP COLUMN IF EXISTS responded_at,
    DROP COLUMN IF EXISTS outcome_reason;
