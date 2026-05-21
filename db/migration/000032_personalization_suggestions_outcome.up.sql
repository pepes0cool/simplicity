ALTER TABLE personalization_suggestions
    ADD COLUMN outcome_reason text,
    ADD COLUMN responded_at timestamptz,
    ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();

ALTER TABLE personalization_suggestions
    DROP CONSTRAINT IF EXISTS personalization_suggestions_status_check;

ALTER TABLE personalization_suggestions
    ADD CONSTRAINT personalization_suggestions_status_check
    CHECK (status IN ('pending', 'accepted', 'rejected', 'dismissed'));

ALTER TABLE personalization_suggestions
    DROP CONSTRAINT IF EXISTS personalization_suggestions_suggestion_type_check;

ALTER TABLE personalization_suggestions
    ADD CONSTRAINT personalization_suggestions_suggestion_type_check
    CHECK (suggestion_type IN ('macro_adjustment', 'workout_adjustment', 'adherence_coaching'));
