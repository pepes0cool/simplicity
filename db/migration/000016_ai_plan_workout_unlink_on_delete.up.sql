ALTER TABLE ai_plan_day_workouts
    ALTER COLUMN workout_id DROP NOT NULL;

ALTER TABLE ai_plan_day_workouts
    DROP CONSTRAINT IF EXISTS ai_plan_day_workouts_workout_id_fkey;

ALTER TABLE ai_plan_day_workouts
    ADD CONSTRAINT ai_plan_day_workouts_workout_id_fkey
        FOREIGN KEY (workout_id) REFERENCES workouts(id) ON DELETE SET NULL;
