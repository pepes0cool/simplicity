CREATE TABLE "user_settings" (
    "user_id" integer PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    "language" varchar NOT NULL DEFAULT 'en',
    "theme" varchar NOT NULL DEFAULT 'system',
    "unit_system" varchar NOT NULL DEFAULT 'metric',
    "push_notifications_enabled" boolean NOT NULL DEFAULT true,
    "nearby_discoverable" boolean NOT NULL DEFAULT true,
    "public_profile" boolean NOT NULL DEFAULT true,
    "show_workout_stats" boolean NOT NULL DEFAULT true,
    "show_nutrition_stats" boolean NOT NULL DEFAULT true,
    "workout_sessions_per_week" integer NOT NULL DEFAULT 3,
    "preferred_workout_duration_minutes" integer NOT NULL DEFAULT 45,
    "created_at" timestamp DEFAULT NOW(),
    "updated_at" timestamp DEFAULT NOW(),
    CONSTRAINT "user_settings_language_check" CHECK (language IN ('en', 'vi')),
    CONSTRAINT "user_settings_theme_check" CHECK (theme IN ('system', 'dark', 'light')),
    CONSTRAINT "user_settings_unit_system_check" CHECK (unit_system IN ('metric', 'imperial')),
    CONSTRAINT "user_settings_sessions_check" CHECK (workout_sessions_per_week BETWEEN 1 AND 14),
    CONSTRAINT "user_settings_duration_check" CHECK (preferred_workout_duration_minutes BETWEEN 10 AND 180)
);

CREATE INDEX "idx_user_settings_nearby_discoverable" ON "user_settings" (nearby_discoverable);
