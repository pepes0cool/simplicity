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

INSERT INTO forums (name, description)
SELECT 'AI Training', 'AI-assisted training plans, recovery insights, and coaching workflows.'
WHERE NOT EXISTS (
    SELECT 1 FROM forums WHERE lower(name) = lower('AI Training')
);

INSERT INTO forums (name, description)
SELECT 'Strength Training', 'Lifting technique, progressive overload, and gym programming.'
WHERE NOT EXISTS (
    SELECT 1 FROM forums WHERE lower(name) = lower('Strength Training')
);

INSERT INTO forums (name, description)
SELECT 'Home Gym', 'Compact equipment, training spaces, and budget setup ideas.'
WHERE NOT EXISTS (
    SELECT 1 FROM forums WHERE lower(name) = lower('Home Gym')
);

INSERT INTO forums (name, description)
SELECT 'Recovery Room', 'Mobility, sleep, soreness, and injury-prevention habits.'
WHERE NOT EXISTS (
    SELECT 1 FROM forums WHERE lower(name) = lower('Recovery Room')
);

INSERT INTO forums (name, description)
SELECT 'Progress Photos', 'Community progress updates, form snapshots, and milestone photos.'
WHERE NOT EXISTS (
    SELECT 1 FROM forums WHERE lower(name) = lower('Progress Photos')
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

-- 3) Ensure demo users exist for Community/Nearby/Requests testing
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
SELECT
    s.first_name,
    s.last_name,
    s.email,
    '$2b$12$ndwJw8b9Lwz8sGBJCeUhbOkaPTtHCae.jnck4JPs.rILFJkg7L5xC',
    s.gender,
    s.date_of_birth,
    s.height_cm,
    s.weight_kg,
    s.role::user_role,
    TRUE,
    ARRAY[s.goal::user_goal],
    s.active_type::active_type,
    timezone('utc', now()),
    timezone('utc', now())
FROM (
    VALUES
        ('Alex', 'Morgan', 'demo.member@simplicity.local', 'male', DATE '1998-04-12', 172.0::float, 68.0::float, 'USER', 'GENERAL_FITNESS', 'MODERATELY ACTIVE'),
        ('Maya', 'Coach', 'demo.trainer@simplicity.local', 'female', DATE '1994-09-08', 165.0::float, 55.0::float, 'TRAINER', 'MUSCLE_GAIN', 'VERY_ACTIVE'),
        ('Lina', 'Pham', 'demo.nutrition@simplicity.local', 'female', DATE '1992-11-21', 160.0::float, 52.0::float, 'NUTRITIONIST', 'HEALTH_MANAGEMENT', 'LIGHTLY ACTIVE')
) AS s(first_name, last_name, email, gender, date_of_birth, height_cm, weight_kg, role, goal, active_type)
WHERE NOT EXISTS (
    SELECT 1
    FROM users u
    WHERE lower(u.email) = lower(s.email)
);

UPDATE users
SET first_name = s.first_name,
    last_name = s.last_name,
    updated_at = timezone('utc', now())
FROM (
    VALUES
        ('Alex', 'Morgan', 'demo.member@simplicity.local'),
        ('Maya', 'Coach', 'demo.trainer@simplicity.local'),
        ('Lina', 'Pham', 'demo.nutrition@simplicity.local')
) AS s(first_name, last_name, email)
WHERE lower(users.email) = lower(s.email)
  AND (users.first_name IS DISTINCT FROM s.first_name OR users.last_name IS DISTINCT FROM s.last_name);

-- 3.1) Seed demo body metric history for dashboard weight chart testing
WITH demo_metric_seed AS (
    SELECT
        u.id AS user_id,
        s.height_cm,
        s.weight_kg,
        date_trunc('day', timezone('utc', now())) - s.age AS recorded_at
    FROM users u
    CROSS JOIN (
        VALUES
            (172.0::float, 72.4::float, interval '180 days'),
            (172.0::float, 71.8::float, interval '150 days'),
            (172.0::float, 70.6::float, interval '120 days'),
            (172.0::float, 69.7::float, interval '90 days'),
            (172.0::float, 69.1::float, interval '60 days'),
            (172.0::float, 68.5::float, interval '30 days'),
            (172.0::float, 68.0::float, interval '0 days')
    ) AS s(height_cm, weight_kg, age)
    WHERE lower(u.email) = lower('demo.member@simplicity.local')
)
INSERT INTO user_body_metrics (user_id, height_cm, weight_kg, source, recorded_at, created_at)
SELECT
    user_id,
    height_cm,
    weight_kg,
    'seed',
    recorded_at,
    recorded_at
FROM demo_metric_seed s
WHERE NOT EXISTS (
    SELECT 1
    FROM user_body_metrics m
    WHERE m.user_id = s.user_id
      AND m.source = 'seed'
      AND m.recorded_at = s.recorded_at
);

-- 3.2) Ensure clearly labeled official/editorial community accounts exist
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
    is_official_account,
    official_label,
    official_badge_style,
    created_at,
    updated_at
)
SELECT
    s.first_name,
    s.last_name,
    s.email,
    '$2b$12$ndwJw8b9Lwz8sGBJCeUhbOkaPTtHCae.jnck4JPs.rILFJkg7L5xC',
    s.gender,
    s.date_of_birth,
    s.height_cm,
    s.weight_kg,
    s.role::user_role,
    TRUE,
    ARRAY[s.goal::user_goal],
    s.active_type::active_type,
    TRUE,
    s.official_label,
    s.official_badge_style,
    timezone('utc', now()),
    timezone('utc', now())
FROM (
    VALUES
        ('Simplicity', 'Coach', 'simplicity.coach@simplicity.local', 'female', DATE '1991-02-14', 168.0::float, 58.0::float, 'TRAINER', 'GENERAL_FITNESS', 'VERY_ACTIVE', 'Simplicity Coach', 'coach'),
        ('Community', 'Team', 'community.team@simplicity.local', 'other', DATE '1990-01-01', 170.0::float, 60.0::float, 'ADMIN', 'GENERAL_FITNESS', 'MODERATELY ACTIVE', 'Community Team', 'official'),
        ('Nutrition', 'Coach', 'nutrition.coach@simplicity.local', 'female', DATE '1989-06-18', 162.0::float, 54.0::float, 'NUTRITIONIST', 'HEALTH_MANAGEMENT', 'LIGHTLY ACTIVE', 'Nutrition Coach', 'nutrition')
) AS s(first_name, last_name, email, gender, date_of_birth, height_cm, weight_kg, role, goal, active_type, official_label, official_badge_style)
WHERE NOT EXISTS (
    SELECT 1
    FROM users u
    WHERE lower(u.email) = lower(s.email)
);

UPDATE users
SET first_name = s.first_name,
    last_name = s.last_name,
    role = s.role::user_role,
    email_verified = TRUE,
    goals = ARRAY[s.goal::user_goal],
    active_type = s.active_type::active_type,
    is_official_account = TRUE,
    official_label = s.official_label,
    official_badge_style = s.official_badge_style,
    updated_at = timezone('utc', now())
FROM (
    VALUES
        ('Simplicity', 'Coach', 'simplicity.coach@simplicity.local', 'TRAINER', 'GENERAL_FITNESS', 'VERY_ACTIVE', 'Simplicity Coach', 'coach'),
        ('Community', 'Team', 'community.team@simplicity.local', 'ADMIN', 'GENERAL_FITNESS', 'MODERATELY ACTIVE', 'Community Team', 'official'),
        ('Nutrition', 'Coach', 'nutrition.coach@simplicity.local', 'NUTRITIONIST', 'HEALTH_MANAGEMENT', 'LIGHTLY ACTIVE', 'Nutrition Coach', 'nutrition')
) AS s(first_name, last_name, email, role, goal, active_type, official_label, official_badge_style)
WHERE lower(users.email) = lower(s.email)
  AND (
      users.first_name IS DISTINCT FROM s.first_name
      OR users.last_name IS DISTINCT FROM s.last_name
      OR users.role IS DISTINCT FROM s.role::user_role
      OR users.email_verified IS DISTINCT FROM TRUE
      OR users.goals IS DISTINCT FROM ARRAY[s.goal::user_goal]
      OR users.active_type IS DISTINCT FROM s.active_type::active_type
      OR users.is_official_account IS DISTINCT FROM TRUE
      OR users.official_label IS DISTINCT FROM s.official_label
      OR users.official_badge_style IS DISTINCT FROM s.official_badge_style
  );

-- 3.2) Ensure a reusable admin-only 100% subscription checkout voucher exists
INSERT INTO voucher_codes (
    code,
    voucher_type,
    active,
    per_user_limit,
    discount_percent,
    applies_to_all_plans,
    created_by_user_id,
    created_at,
    updated_at
)
SELECT
    'ADMIN100',
    'SUBSCRIPTION_DISCOUNT'::voucher_type,
    TRUE,
    100,
    100,
    TRUE,
    u.id,
    timezone('utc', now()),
    timezone('utc', now())
FROM users u
WHERE lower(u.email) = lower('community.team@simplicity.local')
  AND NOT EXISTS (
      SELECT 1
      FROM voucher_codes v
      WHERE v.code = 'ADMIN100'
  );

UPDATE voucher_codes
SET voucher_type = 'SUBSCRIPTION_DISCOUNT'::voucher_type,
    active = TRUE,
    per_user_limit = 100,
    discount_percent = 100,
    applies_to_all_plans = TRUE,
    created_by_user_id = (
        SELECT u.id
        FROM users u
        WHERE lower(u.email) = lower('community.team@simplicity.local')
        LIMIT 1
    ),
    updated_at = timezone('utc', now())
WHERE code = 'ADMIN100'
  AND (
      voucher_type IS DISTINCT FROM 'SUBSCRIPTION_DISCOUNT'::voucher_type
      OR active IS DISTINCT FROM TRUE
      OR per_user_limit IS DISTINCT FROM 100
      OR discount_percent IS DISTINCT FROM 100
      OR applies_to_all_plans IS DISTINCT FROM TRUE
  );

DELETE FROM forum_posts
WHERE title IN ('FDFs', 'hehe', 'SHbxhsx')
   OR content IN ('sasa');

-- 4) Optional sample location cluster for users missing location (rerun-safe)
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

-- 5) Seed participants for up to 5 available users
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

-- 6) Seed deterministic check-ins without duplicates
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

-- 7) Replace generic community filler with clearly official/editorial starter content
DELETE FROM forum_posts
WHERE title IN (
    'Weekly training wins',
    'Simple protein prep ideas',
    'This week challenge check-in',
    'Home gym setup ideas',
    'Mobility after leg day',
    'Post-workout meal photos',
    'AI form check results'
);

WITH official_post_seed AS (
    SELECT
        'Weekly Challenge'::text AS forum_name,
        'Official Challenge Kickoff: 7-Day Workout Streak'::text AS title,
        'Community Team here. This week we are spotlighting the 7-Day Workout Streak challenge. New members can join with one simple goal: finish one intentional workout check-in per day. Use this thread for official reminders, scheduling tips, and milestone updates.'::text AS content,
        'community.team@simplicity.local'::text AS email
    UNION ALL
    SELECT
        'Weekly Challenge',
        'Official Check-In Prompt: Post Your Day 1 Plan',
        'Simplicity Coach here. Drop the time of day you plan to train today and the smallest version of the session you will still count as a win. If you miss your preferred slot, use that fallback immediately instead of skipping the day.',
        'simplicity.coach@simplicity.local'
    UNION ALL
    SELECT
        'General Fitness',
        'Official Beginner Tip: Keep Challenge Workouts Intentionally Small',
        'Simplicity Coach tip: the fastest way to break a streak is making every day feel like a test. For new members, a 15 to 20 minute session still counts. Protect the habit first, then increase intensity once the streak feels automatic.',
        'simplicity.coach@simplicity.local'
    UNION ALL
    SELECT
        'Nutrition Tips',
        'Official Meal Prep Tip: Build a Two-Meal Challenge Safety Net',
        'Nutrition Coach here. During challenge weeks, prep two repeatable meals before you chase variety: one breakfast and one lunch you can assemble in under 10 minutes. That keeps nutrition logging and recovery meals easy even on busy days.',
        'nutrition.coach@simplicity.local'
    UNION ALL
    SELECT
        'Weekly Challenge',
        'Official Weekly Recap: What We Celebrate in Challenge Highlights',
        'Community Team recap format: we highlight consistency, creative problem solving, and supportive check-ins. We do not fabricate member stories. As real participation grows, this thread becomes the place where curated wins and progress trends are summarized for the week.',
        'community.team@simplicity.local'
    UNION ALL
    SELECT
        'AI Training',
        'Official Reward Explainer: How Challenge Progress Unlocks AI',
        'Simplicity Coach here. Some challenges now grant temporary premium AI access or single-use AI credits through the same entitlement system used by paid features. Challenge rewards never create fake subscriptions. They unlock specific tools for a limited time or limited usage so free members can experience the premium AI flow safely.',
        'simplicity.coach@simplicity.local'
),
official_post_targets AS (
    SELECT
        f.id AS forum_id,
        u.id AS user_id,
        s.title,
        s.content
    FROM official_post_seed s
    JOIN forums f ON lower(f.name) = lower(s.forum_name)
    JOIN users u ON lower(u.email) = lower(s.email)
)
INSERT INTO forum_posts (forum_id, user_id, title, content, like_count, dislike_count, created_at, updated_at)
SELECT
    s.forum_id,
    s.user_id,
    s.title,
    s.content,
    0,
    0,
    timezone('utc', now()),
    timezone('utc', now())
FROM official_post_targets s
WHERE NOT EXISTS (
    SELECT 1
    FROM forum_posts p
    WHERE p.forum_id = s.forum_id
      AND p.user_id = s.user_id
      AND p.title = s.title
);

WITH official_comment_seed AS (
    SELECT
        'Official Challenge Kickoff: 7-Day Workout Streak'::text AS post_title,
        'Community Team note: if you are joining late, start with your next local day instead of trying to backfill streaks. We want the experience to feel honest and sustainable.'::text AS content,
        'community.team@simplicity.local'::text AS email
    UNION ALL
    SELECT
        'Official Check-In Prompt: Post Your Day 1 Plan',
        'Simplicity Coach prompt: if your plan depends on perfect motivation, shrink it once more. A realistic fallback beats an ambitious miss.',
        'simplicity.coach@simplicity.local'
    UNION ALL
    SELECT
        'Official Beginner Tip: Keep Challenge Workouts Intentionally Small',
        'Simplicity Coach example: five bodyweight squats, five incline push-ups, and a ten minute walk is a valid minimum session when consistency is the goal.',
        'simplicity.coach@simplicity.local'
    UNION ALL
    SELECT
        'Official Meal Prep Tip: Build a Two-Meal Challenge Safety Net',
        'Nutrition Coach example: choose one protein, one carbohydrate, one fruit, and one easy vegetable so the meal stays repeatable without becoming restrictive.',
        'nutrition.coach@simplicity.local'
    UNION ALL
    SELECT
        'Official Weekly Recap: What We Celebrate in Challenge Highlights',
        'Community Team standard: any future featured highlight must come from real participation and be clearly presented as a curated member spotlight.',
        'community.team@simplicity.local'
    UNION ALL
    SELECT
        'Official Reward Explainer: How Challenge Progress Unlocks AI',
        'Simplicity Coach example: a challenge can grant a temporary unlock for ai_form_check or a single ai_plan_generation credit, and the app will show that access as reward-derived rather than subscription-derived.',
        'simplicity.coach@simplicity.local'
),
official_comment_targets AS (
    SELECT
        p.id AS post_id,
        u.id AS user_id,
        s.content
    FROM official_comment_seed s
    JOIN forum_posts p ON p.title = s.post_title
    JOIN users u ON lower(u.email) = lower(s.email)
)
INSERT INTO forum_comments (post_id, user_id, content, like_count, dislike_count, created_at, updated_at)
SELECT
    s.post_id,
    s.user_id,
    s.content,
    0,
    0,
    timezone('utc', now()),
    timezone('utc', now())
FROM official_comment_targets s
WHERE NOT EXISTS (
    SELECT 1
    FROM forum_comments c
    WHERE c.post_id = s.post_id
      AND c.user_id = s.user_id
      AND c.content = s.content
);

DELETE FROM post_comment_images
WHERE image_url LIKE 'assets/images/forum/%.avif'
   OR image_url LIKE 'assets/images/forum/%.webp';

WITH post_image_seed AS (
    SELECT
        'Official Challenge Kickoff: 7-Day Workout Streak'::text AS title,
        unnest(ARRAY[
            'assets/images/forum/1.jpg',
            'assets/images/forum/2.jpg'
        ]::text[]) AS image_url
    UNION ALL
    SELECT
        'Official Check-In Prompt: Post Your Day 1 Plan',
        unnest(ARRAY[
            'assets/images/forum/7.jpeg',
            'assets/images/forum/8.jpg'
        ]::text[])
    UNION ALL
    SELECT
        'Official Beginner Tip: Keep Challenge Workouts Intentionally Small',
        unnest(ARRAY[
            'assets/images/forum/1.jpg',
            'assets/images/forum/6.jpg'
        ]::text[])
    UNION ALL
    SELECT
        'Official Meal Prep Tip: Build a Two-Meal Challenge Safety Net',
        unnest(ARRAY[
            'assets/images/forum/5.jpeg',
            'assets/images/forum/9.jpeg'
        ]::text[])
    UNION ALL
    SELECT
        'Official Weekly Recap: What We Celebrate in Challenge Highlights',
        unnest(ARRAY[
            'assets/images/forum/2.jpg',
            'assets/images/forum/8.jpg'
        ]::text[])
    UNION ALL
    SELECT
        'Official Reward Explainer: How Challenge Progress Unlocks AI',
        unnest(ARRAY[
            'assets/images/forum/2.jpg',
            'assets/images/forum/7.jpeg'
        ]::text[])
),
target_post_images AS (
    SELECT
        p.id AS target_id,
        s.image_url
    FROM post_image_seed s
    JOIN forum_posts p ON p.title = s.title
)
INSERT INTO post_comment_images (target_type, target_id, image_url)
SELECT 'POST', target_id, image_url
FROM target_post_images
ON CONFLICT (target_type, target_id, image_url) DO NOTHING;

WITH comment_image_seed AS (
    SELECT
        'Simplicity Coach example: five bodyweight squats, five incline push-ups, and a ten minute walk is a valid minimum session when consistency is the goal.'::text AS content,
        'assets/images/forum/6.jpg'::text AS image_url
    UNION ALL
    SELECT
        'Nutrition Coach example: choose one protein, one carbohydrate, one fruit, and one easy vegetable so the meal stays repeatable without becoming restrictive.',
        'assets/images/forum/9.jpeg'
),
target_comment_images AS (
    SELECT
        c.id AS target_id,
        s.image_url
    FROM comment_image_seed s
    JOIN forum_comments c ON c.content = s.content
)
INSERT INTO post_comment_images (target_type, target_id, image_url)
SELECT 'COMMENT', target_id, image_url
FROM target_comment_images
ON CONFLICT (target_type, target_id, image_url) DO NOTHING;

-- 9) Seed fallback user locations so Nearby can work in dev
WITH users_without_location AS (
    SELECT
        id,
        row_number() OVER (ORDER BY id) AS rn
    FROM users
    WHERE location IS NULL
)
UPDATE users u
SET
    location = ST_SetSRID(
        ST_MakePoint(
            106.7000 + ((w.rn - 1) * 0.0025),
            10.7760 + ((w.rn - 1) * 0.0020)
        ),
        4326
    )::geography,
    updated_at = timezone('utc', now())
FROM users_without_location w
WHERE u.id = w.id;

-- 10) Seed lightweight connections for Nearby/Requests demo (idempotent)
WITH base_users AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM users
    ORDER BY id
    LIMIT 3
),
u1 AS (SELECT id FROM base_users WHERE rn = 1),
u2 AS (SELECT id FROM base_users WHERE rn = 2)
INSERT INTO user_connections (
    user_a_id,
    user_b_id,
    status,
    connection_type,
    initiated_by,
    created_at,
    updated_at
)
SELECT
    LEAST(a.id, b.id),
    GREATEST(a.id, b.id),
    'PENDING'::connection_status,
    'FRIEND'::connection_type,
    b.id,
    timezone('utc', now()),
    timezone('utc', now())
FROM u1 a
CROSS JOIN u2 b
WHERE a.id IS NOT NULL
  AND b.id IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM user_connections uc
      WHERE uc.user_a_id = LEAST(a.id, b.id)
        AND uc.user_b_id = GREATEST(a.id, b.id)
        AND uc.connection_type = 'FRIEND'::connection_type
  );

WITH base_users AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM users
    ORDER BY id
    LIMIT 3
),
u1 AS (SELECT id FROM base_users WHERE rn = 1),
u3 AS (SELECT id FROM base_users WHERE rn = 3)
INSERT INTO user_connections (
    user_a_id,
    user_b_id,
    status,
    connection_type,
    initiated_by,
    created_at,
    updated_at
)
SELECT
    LEAST(a.id, c.id),
    GREATEST(a.id, c.id),
    'ACTIVE'::connection_status,
    'FRIEND'::connection_type,
    a.id,
    timezone('utc', now()),
    timezone('utc', now())
FROM u1 a
CROSS JOIN u3 c
WHERE a.id IS NOT NULL
  AND c.id IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM user_connections uc
      WHERE uc.user_a_id = LEAST(a.id, c.id)
        AND uc.user_b_id = GREATEST(a.id, c.id)
        AND uc.connection_type = 'FRIEND'::connection_type
  );
