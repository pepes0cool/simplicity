# Dev Seed

## Local Command

```bash
psql "postgresql://root:secret@localhost:5432/simplicity?sslmode=disable" -f db/seed/dev_seed.sql
```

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
- If there are fewer than 5 users, seeding still succeeds with available users only.
