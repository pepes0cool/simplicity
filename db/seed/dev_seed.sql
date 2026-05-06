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
    '$2a$10$devseedonlyplaceholderhashvalue000000000000000000000000',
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

-- 7) Seed sample forum posts and comments (only when users exist)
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

-- 8) Fallback forum posts/comments for low-user environments (idempotent)
WITH fallback_user AS (
    SELECT id FROM users ORDER BY id LIMIT 1
),
forum_seed AS (
    SELECT
        'General Fitness'::text AS forum_name,
        'Weekly training wins'::text AS title,
        'Share one training win from this week and what helped you stay consistent.'::text AS content
    UNION ALL
    SELECT
        'Nutrition Tips',
        'Simple protein prep ideas',
        'Batch-cooking protein on Sunday saves time all week. What are your go-to options?'
    UNION ALL
    SELECT
        'Weekly Challenge',
        'This week challenge check-in',
        'Post your current streak and one tip that keeps you accountable.'
)
INSERT INTO forum_posts (forum_id, user_id, title, content, like_count, dislike_count, created_at, updated_at)
SELECT
    f.id,
    u.id,
    s.title,
    s.content,
    0,
    0,
    timezone('utc', now()),
    timezone('utc', now())
FROM forum_seed s
JOIN forums f ON lower(f.name) = lower(s.forum_name)
CROSS JOIN fallback_user u
WHERE NOT EXISTS (
    SELECT 1
    FROM forum_posts p
    WHERE p.forum_id = f.id
      AND p.title = s.title
);

WITH fallback_comment_user AS (
    SELECT COALESCE(
        (SELECT id FROM users ORDER BY id OFFSET 1 LIMIT 1),
        (SELECT id FROM users ORDER BY id LIMIT 1)
    ) AS id
),
comment_seed AS (
    SELECT
        'Weekly training wins'::text AS title,
        'My win: 4 sessions done before Friday. Pre-scheduling workouts helped a lot.'::text AS content
    UNION ALL
    SELECT
        'Simple protein prep ideas',
        'I prep chicken + tofu for 3 days and rotate sauces to keep it easy.'
    UNION ALL
    SELECT
        'This week challenge check-in',
        'Current streak: 5 days. Logging before bedtime keeps me on track.'
),
target_posts AS (
    SELECT
        c.content,
        (
            SELECT p.id
            FROM forum_posts p
            WHERE p.title = c.title
            ORDER BY p.id
            LIMIT 1
        ) AS post_id
    FROM comment_seed c
)
INSERT INTO forum_comments (post_id, user_id, content, like_count, dislike_count, created_at, updated_at)
SELECT
    p.post_id,
    u.id,
    p.content,
    0,
    0,
    timezone('utc', now()),
    timezone('utc', now())
FROM target_posts p
CROSS JOIN fallback_comment_user u
WHERE p.post_id IS NOT NULL
  AND u.id IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM forum_comments c
      WHERE c.post_id = p.post_id
        AND c.content = p.content
  );

-- 8.1) Seed extra local forum activity and imagery for mobile dev assets (idempotent)
WITH fallback_user AS (
    SELECT id FROM users ORDER BY id LIMIT 1
),
extra_forum_seed AS (
    SELECT
        'Home Gym'::text AS forum_name,
        'Home gym setup ideas'::text AS title,
        'Small spaces can still work well. Share your favorite compact equipment and layout tricks.'::text AS content
    UNION ALL
    SELECT
        'Recovery Room',
        'Mobility after leg day',
        'What stretches or recovery work help you walk normally after a heavy squat session?'
    UNION ALL
    SELECT
        'Progress Photos',
        'Post-workout meal photos',
        'Drop the meals that help you recover without feeling too heavy.'
    UNION ALL
    SELECT
        'AI Training',
        'AI form check results',
        'Share screenshots or notes from your latest AI form check and what you adjusted next.'
)
INSERT INTO forum_posts (forum_id, user_id, title, content, like_count, dislike_count, created_at, updated_at)
SELECT
    f.id,
    u.id,
    s.title,
    s.content,
    0,
    0,
    timezone('utc', now()),
    timezone('utc', now())
FROM extra_forum_seed s
JOIN forums f ON lower(f.name) = lower(s.forum_name)
CROSS JOIN fallback_user u
WHERE NOT EXISTS (
    SELECT 1
    FROM forum_posts p
    WHERE p.forum_id = f.id
      AND p.title = s.title
);

DELETE FROM forum_posts p
USING forums f
WHERE p.forum_id = f.id
  AND lower(f.name) = lower('Home Gym')
  AND p.title = 'Weekly training wins'
  AND p.content = 'Share one training win from this week and what helped you stay consistent.';

DELETE FROM forum_posts p
USING forums f
WHERE p.forum_id = f.id
  AND lower(f.name) = lower('General Fitness')
  AND p.title = 'Home gym setup ideas'
  AND p.content = 'Small spaces can still work well. Share your favorite compact equipment and layout tricks.';

WITH fallback_comment_user AS (
    SELECT COALESCE(
        (SELECT id FROM users ORDER BY id OFFSET 1 LIMIT 1),
        (SELECT id FROM users ORDER BY id LIMIT 1)
    ) AS id
),
extra_comment_seed AS (
    SELECT
        'Home gym setup ideas'::text AS title,
        'Adjustable dumbbells and a foldable bench have been the best space savers for me.'::text AS content
    UNION ALL
    SELECT
        'Mobility after leg day',
        'Five minutes of couch stretch and light cycling makes a big difference.'
    UNION ALL
    SELECT
        'Post-workout meal photos',
        'Rice, eggs, greens, and fruit is my easiest recovery plate.'
    UNION ALL
    SELECT
        'AI form check results',
        'The elbow cue helped my push-ups feel much more stable.'
),
target_extra_posts AS (
    SELECT
        c.content,
        (
            SELECT p.id
            FROM forum_posts p
            WHERE p.title = c.title
            ORDER BY p.id
            LIMIT 1
        ) AS post_id
    FROM extra_comment_seed c
)
INSERT INTO forum_comments (post_id, user_id, content, like_count, dislike_count, created_at, updated_at)
SELECT
    p.post_id,
    u.id,
    p.content,
    0,
    0,
    timezone('utc', now()),
    timezone('utc', now())
FROM target_extra_posts p
CROSS JOIN fallback_comment_user u
WHERE p.post_id IS NOT NULL
  AND u.id IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM forum_comments c
      WHERE c.post_id = p.post_id
        AND c.content = p.content
  );

DELETE FROM post_comment_images
WHERE image_url LIKE 'assets/images/forum/%.avif'
   OR image_url LIKE 'assets/images/forum/%.webp';

WITH post_image_seed AS (
    SELECT
        'Weekly training wins'::text AS title,
        unnest(ARRAY[
            'assets/images/forum/1.jpg',
            'assets/images/forum/2.jpg',
            'assets/images/forum/5.jpeg'
        ]::text[]) AS image_url
    UNION ALL
    SELECT
        'Simple protein prep ideas',
        unnest(ARRAY[
            'assets/images/forum/5.jpeg',
            'assets/images/forum/6.jpg',
            'assets/images/forum/9.jpeg'
        ]::text[])
    UNION ALL
    SELECT
        'This week challenge check-in',
        unnest(ARRAY[
            'assets/images/forum/7.jpeg',
            'assets/images/forum/8.jpg',
            'assets/images/forum/9.jpeg'
        ]::text[])
    UNION ALL
    SELECT
        'Home gym setup ideas',
        unnest(ARRAY[
            'assets/images/forum/1.jpg',
            'assets/images/forum/6.jpg',
            'assets/images/forum/8.jpg'
        ]::text[])
    UNION ALL
    SELECT
        'Mobility after leg day',
        unnest(ARRAY[
            'assets/images/forum/7.jpeg',
            'assets/images/forum/8.jpg'
        ]::text[])
    UNION ALL
    SELECT
        'Post-workout meal photos',
        unnest(ARRAY[
            'assets/images/forum/5.jpeg',
            'assets/images/forum/9.jpeg'
        ]::text[])
    UNION ALL
    SELECT
        'AI form check results',
        unnest(ARRAY[
            'assets/images/forum/2.jpg',
            'assets/images/forum/7.jpeg',
            'assets/images/forum/8.jpg'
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
        'My win: 4 sessions done before Friday. Pre-scheduling workouts helped a lot.'::text AS content,
        'assets/images/forum/2.jpg'::text AS image_url
    UNION ALL
    SELECT
        'I prep chicken + tofu for 3 days and rotate sauces to keep it easy.',
        'assets/images/forum/5.jpeg'
    UNION ALL
    SELECT
        'Current streak: 5 days. Logging before bedtime keeps me on track.',
        'assets/images/forum/8.jpg'
    UNION ALL
    SELECT
        'Adjustable dumbbells and a foldable bench have been the best space savers for me.',
        'assets/images/forum/6.jpg'
    UNION ALL
    SELECT
        'Five minutes of couch stretch and light cycling makes a big difference.',
        'assets/images/forum/7.jpeg'
    UNION ALL
    SELECT
        'Rice, eggs, greens, and fruit is my easiest recovery plate.',
        'assets/images/forum/9.jpeg'
    UNION ALL
    SELECT
        'The elbow cue helped my push-ups feel much more stable.',
        'assets/images/forum/2.jpg'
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

WITH demo_author_assignment AS (
    SELECT
        title,
        email
    FROM (
        VALUES
            ('Weekly training wins', 'demo.member@simplicity.local'),
            ('Simple protein prep ideas', 'demo.nutrition@simplicity.local'),
            ('This week challenge check-in', 'demo.member@simplicity.local'),
            ('Home gym setup ideas', 'demo.member@simplicity.local'),
            ('Mobility after leg day', 'demo.trainer@simplicity.local'),
            ('Post-workout meal photos', 'demo.nutrition@simplicity.local'),
            ('AI form check results', 'demo.trainer@simplicity.local')
    ) AS s(title, email)
),
demo_author_users AS (
    SELECT
        a.title,
        u.id AS user_id
    FROM demo_author_assignment a
    JOIN users u ON lower(u.email) = lower(a.email)
)
UPDATE forum_posts p
SET user_id = u.user_id,
    updated_at = timezone('utc', now())
FROM demo_author_users u
WHERE p.title = u.title
  AND p.user_id IS DISTINCT FROM u.user_id;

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
