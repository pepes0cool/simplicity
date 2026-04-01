-- Dev seed for Community + Challenge demo data.
-- Idempotent by natural-key checks and ON CONFLICT clauses.

-- 1) Ensure core forums exist (natural-key: forum name)
INSERT INTO forums (name, description)
SELECT 'General Fitness', 'General fitness discussion, wins, and accountability.'
WHERE NOT EXISTS (
    SELECT 1 FROM forums WHERE lower(name) = lower('General Fitness')
);

INSERT INTO forums (name, description)
SELECT 'Nutrition Tips', 'Meal prep, nutrition habits, and macro strategies.'
WHERE NOT EXISTS (
    SELECT 1 FROM forums WHERE lower(name) = lower('Nutrition Tips')
);

INSERT INTO forums (name, description)
SELECT 'Weekly Challenge', 'Weekly challenge progress updates and support.'
WHERE NOT EXISTS (
    SELECT 1 FROM forums WHERE lower(name) = lower('Weekly Challenge')
);

-- 2) Upsert deterministic challenge catalog (slug-based idempotency)
WITH now_utc AS (
    SELECT date_trunc('day', timezone('utc', now())) AS day_utc
)
INSERT INTO challenges (
    slug,
    title,
    description,
    kind,
    visibility,
    starts_at,
    ends_at,
    is_active,
    created_by,
    created_at,
    updated_at
)
SELECT
    s.slug,
    s.title,
    s.description,
    s.kind,
    'PUBLIC',
    s.starts_at,
    s.ends_at,
    TRUE,
    NULL,
    timezone('utc', now()),
    timezone('utc', now())
FROM now_utc,
LATERAL (
    VALUES
        (
            '7-day-workout-streak',
            '7-day Workout Streak',
            'Complete at least one workout check-in each day for 7 days.',
            'WORKOUT_STREAK',
            now_utc.day_utc - interval '6 days',
            now_utc.day_utc + interval '1 day'
        ),
        (
            'daily-nutrition-logging',
            'Daily Nutrition Logging',
            'Log your nutrition daily to build consistency.',
            'NUTRITION_STREAK',
            now_utc.day_utc - interval '7 days',
            now_utc.day_utc + interval '14 days'
        ),
        (
            '10k-steps-daily',
            '10k Steps Daily',
            'Hit your daily step goal and check in to stay on track.',
            'DAILY_STEPS',
            now_utc.day_utc - interval '7 days',
            now_utc.day_utc + interval '14 days'
        )
) AS s(slug, title, description, kind, starts_at, ends_at)
ON CONFLICT (slug)
DO UPDATE SET
    title = EXCLUDED.title,
    description = EXCLUDED.description,
    kind = EXCLUDED.kind,
    visibility = EXCLUDED.visibility,
    starts_at = EXCLUDED.starts_at,
    ends_at = EXCLUDED.ends_at,
    is_active = EXCLUDED.is_active,
    updated_at = timezone('utc', now());

-- 3) Optional sample location cluster for users missing location (rerun-safe)
WITH users_missing_location AS (
    SELECT id, row_number() OVER (ORDER BY id) - 1 AS rn
    FROM users
    WHERE location IS NULL
    ORDER BY id
    LIMIT 25
)
UPDATE users AS u
SET location = ST_SetSRID(
        ST_MakePoint(
            106.6297 + ((uml.rn % 5)::float * 0.0020),
            10.8231 + ((uml.rn / 5)::float * 0.0020)
        ),
        4326
    )::geography,
    updated_at = timezone('utc', now())
FROM users_missing_location AS uml
WHERE u.id = uml.id;

-- 4) Seed participants for up to 5 available users
WITH selected_users AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM users
    ORDER BY id
    LIMIT 5
),
selected_challenges AS (
    SELECT id, slug
    FROM challenges
    WHERE slug IN ('7-day-workout-streak', 'daily-nutrition-logging', '10k-steps-daily')
)
INSERT INTO challenge_participants (challenge_id, user_id, joined_at, status)
SELECT
    c.id,
    u.id,
    timezone('utc', now()) - interval '2 days',
    'JOINED'
FROM selected_users AS u
CROSS JOIN selected_challenges AS c
ON CONFLICT (challenge_id, user_id)
DO UPDATE SET status = EXCLUDED.status;

-- 5) Seed deterministic check-ins without duplicates
WITH selected_users AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM users
    ORDER BY id
    LIMIT 5
),
selected_challenges AS (
    SELECT id, slug
    FROM challenges
    WHERE slug IN ('7-day-workout-streak', 'daily-nutrition-logging', '10k-steps-daily')
),
seed_days AS (
    SELECT generate_series(0, 4) AS day_offset
),
base_day AS (
    SELECT date_trunc('day', timezone('utc', now()))::date AS today_utc
)
INSERT INTO challenge_checkins (
    challenge_id,
    user_id,
    checkin_date,
    value,
    note,
    created_at
)
SELECT
    c.id,
    u.id,
    (b.today_utc - d.day_offset)::date AS checkin_date,
    CASE
        WHEN c.slug = '10k-steps-daily' THEN 10000 + (u.rn * 250) + (d.day_offset * 100)
        WHEN c.slug = 'daily-nutrition-logging' THEN 1
        ELSE 1
    END AS value,
    CASE
        WHEN c.slug = '10k-steps-daily' THEN 'Daily steps check-in'
        WHEN c.slug = 'daily-nutrition-logging' THEN 'Nutrition log completed'
        ELSE 'Workout completed'
    END AS note,
    timezone('utc', now()) - make_interval(days => d.day_offset)
FROM selected_users AS u
CROSS JOIN selected_challenges AS c
CROSS JOIN seed_days AS d
CROSS JOIN base_day AS b
ON CONFLICT (challenge_id, user_id, checkin_date)
DO UPDATE SET
    value = EXCLUDED.value,
    note = EXCLUDED.note;

-- 6) Seed sample forum posts and comments (only when users exist)
WITH first_user AS (
    SELECT id FROM users ORDER BY id LIMIT 1
),
fitness_forum AS (
    SELECT id FROM forums WHERE lower(name) = lower('General Fitness') LIMIT 1
)
INSERT INTO forum_posts (forum_id, user_id, title, content, like_count, dislike_count, created_at, updated_at)
SELECT
    f.id,
    u.id,
    'Weekly training wins',
    'Share one training win from this week and what helped you stay consistent.',
    0,
    0,
    timezone('utc', now()),
    timezone('utc', now())
FROM first_user AS u
CROSS JOIN fitness_forum AS f
WHERE NOT EXISTS (
    SELECT 1
    FROM forum_posts p
    WHERE p.forum_id = f.id
      AND p.user_id = u.id
      AND p.title = 'Weekly training wins'
);

WITH second_user AS (
    SELECT id FROM users ORDER BY id OFFSET 1 LIMIT 1
),
nutrition_forum AS (
    SELECT id FROM forums WHERE lower(name) = lower('Nutrition Tips') LIMIT 1
)
INSERT INTO forum_posts (forum_id, user_id, title, content, like_count, dislike_count, created_at, updated_at)
SELECT
    f.id,
    u.id,
    'Simple protein prep ideas',
    'Batch-cooking protein on Sunday saves time all week. What are your go-to options?',
    0,
    0,
    timezone('utc', now()),
    timezone('utc', now())
FROM second_user AS u
CROSS JOIN nutrition_forum AS f
WHERE NOT EXISTS (
    SELECT 1
    FROM forum_posts p
    WHERE p.forum_id = f.id
      AND p.user_id = u.id
      AND p.title = 'Simple protein prep ideas'
);

WITH third_user AS (
    SELECT id FROM users ORDER BY id OFFSET 2 LIMIT 1
),
challenge_forum AS (
    SELECT id FROM forums WHERE lower(name) = lower('Weekly Challenge') LIMIT 1
)
INSERT INTO forum_posts (forum_id, user_id, title, content, like_count, dislike_count, created_at, updated_at)
SELECT
    f.id,
    u.id,
    'This week challenge check-in',
    'Post your current streak and one tip that keeps you accountable.',
    0,
    0,
    timezone('utc', now()),
    timezone('utc', now())
FROM third_user AS u
CROSS JOIN challenge_forum AS f
WHERE NOT EXISTS (
    SELECT 1
    FROM forum_posts p
    WHERE p.forum_id = f.id
      AND p.user_id = u.id
      AND p.title = 'This week challenge check-in'
);

WITH comment_user AS (
    SELECT id FROM users ORDER BY id OFFSET 1 LIMIT 1
),
fitness_post AS (
    SELECT p.id
    FROM forum_posts p
    JOIN forums f ON f.id = p.forum_id
    WHERE lower(f.name) = lower('General Fitness')
      AND p.title = 'Weekly training wins'
    ORDER BY p.id
    LIMIT 1
)
INSERT INTO forum_comments (post_id, user_id, content, like_count, dislike_count, created_at, updated_at)
SELECT
    p.id,
    u.id,
    'My win: 4 sessions done before Friday. Pre-scheduling workouts helped a lot.',
    0,
    0,
    timezone('utc', now()),
    timezone('utc', now())
FROM fitness_post AS p
CROSS JOIN comment_user AS u
WHERE NOT EXISTS (
    SELECT 1
    FROM forum_comments c
    WHERE c.post_id = p.id
      AND c.user_id = u.id
      AND c.content = 'My win: 4 sessions done before Friday. Pre-scheduling workouts helped a lot.'
);
