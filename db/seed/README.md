# Dev Seed

## Local Command

```bash
psql "postgresql://root:secret@localhost:5432/simplicity?sslmode=disable" -f db/seed/dev_seed.sql
```

## Local Admin Command

```bash
psql "postgresql://root:secret@localhost:5432/simplicity?sslmode=disable" -f db/seed/admin_local.sql
```

Local admin credentials after seeding:

- `email`: `admin@simplicity.local`
- `password`: `Admin123!`

## Expected Output (Concise)

You should see successful `INSERT 0 <n>` / `UPDATE <n>` lines and no SQL errors.

Quick verification query:

```bash
psql "postgresql://root:secret@localhost:5432/simplicity?sslmode=disable" -c "
SELECT
  (SELECT COUNT(*) FROM challenges WHERE slug IN ('7-day-workout-streak','daily-nutrition-logging','10k-steps-daily')) AS challenge_count,
  (SELECT COUNT(*) FROM forums WHERE lower(name) IN (lower('General Fitness'), lower('Nutrition Tips'), lower('Weekly Challenge'), lower('AI Training'))) AS forum_count;
"
```

Expected:

- `challenge_count = 3`
- `forum_count = 4`

## Rerun Safety

- Running `db/seed/dev_seed.sql` multiple times does not create duplicate challenges, forum records, participants, or same-day check-ins.
- Running `db/seed/admin_local.sql` multiple times keeps the same local admin account and re-applies the `ADMIN` role plus known password.
- If there are fewer than 5 users, seeding still succeeds with available users only.
- The forum/community starter content is seeded only from clearly labeled official accounts. The seed does not fabricate ordinary member posts.

## Official Community Seed

`db/seed/dev_seed.sql` creates these official/editorial accounts when they do not already exist:

- `simplicity.coach@simplicity.local` with label `Simplicity Coach`
- `community.team@simplicity.local` with label `Community Team`
- `nutrition.coach@simplicity.local` with label `Nutrition Coach`

These users are marked with:

- `users.is_official_account = true`
- `users.official_label`
- `users.official_badge_style`

The dev seed replaces older generic forum filler with official challenge-focused starter content:

- `Official Challenge Kickoff: 7-Day Workout Streak`
- `Official Check-In Prompt: Post Your Day 1 Plan`
- `Official Beginner Tip: Keep Challenge Workouts Intentionally Small`
- `Official Meal Prep Tip: Build a Two-Meal Challenge Safety Net`
- `Official Weekly Recap: What We Celebrate in Challenge Highlights`
- `Official Reward Explainer: How Challenge Progress Unlocks AI`

Each seeded comment is also authored by an official account. API responses expose the official-account metadata, and the Flutter forum feed/detail UI renders a visible label badge so seeded content is distinct from user-generated posts.

## Seeded Voucher

`db/seed/dev_seed.sql` also ensures a checkout voucher exists for admin testing:

- code: `ADMIN100`
- type: `subscription_discount`
- effect: `100%` off subscription checkout
- scope: all plans
- per-user limit: `100`

The seeded voucher is created under the official admin account `community.team@simplicity.local`.
