CREATE TABLE personalization_logs (
    id bigserial PRIMARY KEY,
    user_id integer NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    plan_id integer REFERENCES ai_plans(id) ON DELETE SET NULL,
    trigger_type text NOT NULL CHECK (trigger_type IN ('daily_eval', 'manual_refresh', 'initial_plan')),
    decision_data jsonb NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE personalization_suggestions (
    id bigserial PRIMARY KEY,
    user_id integer NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    suggestion_type text NOT NULL CHECK (suggestion_type IN ('macro_adjustment', 'workout_adjustment')),
    title text NOT NULL,
    body text NOT NULL,
    payload jsonb NOT NULL,
    status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected')),
    created_at timestamptz NOT NULL DEFAULT now(),
    resolved_at timestamptz
);

CREATE INDEX idx_personalization_logs_user_latest ON personalization_logs(user_id, created_at DESC);
CREATE INDEX idx_personalization_logs_plan_latest ON personalization_logs(user_id, plan_id, created_at DESC);
CREATE INDEX idx_personalization_suggestions_user_status ON personalization_suggestions(user_id, status, created_at DESC);
