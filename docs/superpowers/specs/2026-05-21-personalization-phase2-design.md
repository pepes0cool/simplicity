# Personalization & Tracking Engine — Phase 2 (Backend)

**Status:** approved for implementation (2026-05-21)
**Scope:** Backend only. No mobile UI changes. No commit/push without explicit request.

Phase 1 delivered structured personalization decision logs (`personalization_logs`),
the `personalization_suggestions` table (insert-only), and the read-only "why"
endpoints. Phase 2 makes the engine reactive: it extracts progress signals,
generates non-duplicate suggestions, and exposes feedback + evaluation endpoints.

## 1. Schema changes

Migration `000032_personalization_suggestions_outcome` (style: numbered up/down,
double-quoted identifiers, matching existing files):

- Extend `status` CHECK to `pending / accepted / rejected / dismissed`
  (`dismissed` ≠ `rejected`: rejected = user disagrees; dismissed = user closed
  it but the same signal may resurface it later).
- Extend `suggestion_type` CHECK to add `adherence_coaching` alongside
  `macro_adjustment` and `workout_adjustment`.
- Add nullable columns: `outcome_reason text`, `responded_at timestamptz`.
- Add `updated_at timestamptz NOT NULL DEFAULT now()`.
- Backward compatible: existing rows keep their status; new columns default/NULL.

Down migration reverts the columns and restores the original CHECK constraints.

## 2. Reactive signal extractors (`api/personalization_signals.go`)

Pure functions over already-fetched rows so they are unit-testable without a DB.
Each returns a "sufficient data" flag; insufficient data → no signal.

- **weightTrend**: rolling average + stall detector from `user_body_metrics`
  over a 14-day window. Requires ≥3 weigh-ins. Computes % change between the
  first-half and second-half averages. Stall = |change| < 0.5%.
- **nutritionAdherence**: from `user_nutrition_logs` (status `LOGGED`) summed per
  day vs the current AI plan `daily_target_calories`. Requires ≥4 logged days in
  the window. Adherence = fraction of logged days within ±15% of target.
- **workoutCompletion**: completed `workout_sessions` (`end_time` not null) in the
  trailing week vs current plan `sessions_per_week`. Ratio capped at 1.0.
- **RPE / fatigue**: SKIPPED — no RPE/exertion column in current schema. Recorded
  as a Phase 3 gap.
- **body-composition delta**: SKIPPED — `user_body_metrics` stores only
  height/weight, no body-fat/muscle-mass. Recorded as a Phase 3 gap. The
  "weight stable but body comp improving → keep plan" rule cannot be evaluated
  and is deferred.

## 3. Suggestion generation (`api/personalization_engine.go`)

Given the signals, produce at most one suggestion per type per run:

- Weight stall (goal = weight loss) AND nutrition adherence ≥ 0.8
  → `macro_adjustment`: reduce calories 100–150 kcal.
- Nutrition adherence < 0.5 (with enough data)
  → `adherence_coaching`: simplify meal plan / adherence support.
- Workout completion < 0.6 (with enough data)
  → `workout_adjustment`: reduce volume / adjust schedule.

Guardrails:
- Only generate when the underlying signal has sufficient data.
- Dedup: skip if a `pending` suggestion of the same `suggestion_type` already
  exists for the user (`CountPendingSuggestionsByType`).

The evaluator also writes a `personalization_logs` row (trigger `daily_eval`)
capturing the signals + emitted suggestions for observability.

## 4. Endpoints

- `GET /api/personalization/suggestions` (auth): returns the caller's pending
  suggestions plus recently resolved ones, newest first.
- `POST /api/personalization/suggestions/:id/outcome` (auth): body
  `{ "outcome": "accepted"|"rejected"|"dismissed", "reason": "optional" }`.
  Owner-only (404 if the suggestion belongs to another user). Sets status,
  `responded_at`, `outcome_reason`, `updated_at`, and `resolved_at`.
- `POST /api/admin/personalization/evaluate` (admin): body
  `{ "user_id": <int, optional>, "all": <bool, optional> }`. Evaluates one user
  or all active users. Returns a per-user summary of generated suggestion counts.

## 5. Queries (sqlc, regenerated via `make sqlc`)

`db/query/personalization.sql` additions:
- `ListUserSuggestions` — pending + recent for a user.
- `GetSuggestionByID` — for owner check.
- `UpdateSuggestionOutcome` — set status/reason/responded_at/updated_at/resolved_at.
- `CountPendingSuggestionsByType` — dedup guard.

`db/query/personalization.sql` (signal inputs):
- `SumLoggedNutritionByDay` — daily logged calories in a date range.
- `CountCompletedWorkoutSessionsSince` — completed sessions since a timestamp.
(`ListUserBodyMetricsBetween` already exists for weight trend.)

## 6. Tests

- Signal extractors: stall vs trend, adherence high/low, completion ratio,
  insufficient-data returns no signal.
- Engine: generates expected suggestion per rule; no suggestion when data thin;
  no duplicate when a pending suggestion of same type exists.
- Outcome endpoint: valid outcomes succeed; invalid outcome → 400; non-owner →
  404; unknown id → 404.
- Run targeted `go test ./api/...` then `go test ./...` if feasible.

## 7. Known gaps for mobile UI Phase 3

- RPE/fatigue and body-composition signals require new schema before they can be
  surfaced.
- Suggestions are surfaced only; no auto-edit of meal/workout plans yet (product
  decision pending).
- No push notification wiring for new suggestions in this phase.
