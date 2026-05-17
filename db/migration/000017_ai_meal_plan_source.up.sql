ALTER TABLE meal_plans
    ADD COLUMN source_ai_plan_id integer REFERENCES ai_plans(id) ON DELETE SET NULL,
    ADD COLUMN source_ai_plan_day_number integer;

ALTER TABLE meal_plans
    ADD CONSTRAINT chk_meal_plans_source_ai_plan_day_number
        CHECK (
            source_ai_plan_day_number IS NULL
            OR (source_ai_plan_day_number >= 1 AND source_ai_plan_day_number <= 7)
        );

CREATE INDEX idx_meal_plans_source_ai_plan_id
    ON meal_plans (source_ai_plan_id);
