-- Local admin seed.
-- Safe to rerun: ensures one deterministic admin account for local development.

INSERT INTO users (
    first_name,
    last_name,
    email,
    password_hash,
    gender,
    date_of_birth,
    height_cm,
    weight_kg,
    role,
    email_verified,
    goals,
    active_type,
    created_at,
    updated_at
)
VALUES (
    'Local',
    'Admin',
    'admin@simplicity.local',
    '$2a$10$GdH/VvA4mPM6SNDT4weDr.B3dJMwsnxl2/HPwNSlyCZKBeZcvFsFG',
    'other',
    DATE '1995-01-01',
    170.0,
    65.0,
    'ADMIN',
    TRUE,
    ARRAY['GENERAL_FITNESS']::user_goal[],
    'MODERATELY ACTIVE',
    timezone('utc', now()),
    timezone('utc', now())
)
ON CONFLICT (email)
DO UPDATE SET
    first_name = EXCLUDED.first_name,
    last_name = EXCLUDED.last_name,
    password_hash = EXCLUDED.password_hash,
    gender = EXCLUDED.gender,
    date_of_birth = EXCLUDED.date_of_birth,
    height_cm = EXCLUDED.height_cm,
    weight_kg = EXCLUDED.weight_kg,
    role = 'ADMIN',
    email_verified = TRUE,
    goals = EXCLUDED.goals,
    active_type = EXCLUDED.active_type,
    updated_at = timezone('utc', now());
