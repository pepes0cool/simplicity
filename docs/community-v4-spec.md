# Community V4 + Challenge V1 Contract (Release Candidate)

This document freezes API behavior for Community + Challenge release prep.

## Envelope

All endpoints return `ResponseAPI`:

```json
{
  "success": true,
  "message": "optional",
  "data": {}
}
```

On error:

```json
{
  "success": false,
  "error_code": "BAD_REQUEST",
  "message": "The request is invalid.",
  "field": "page",
  "retryable": false
}
```

## Pagination Contract

For paginated endpoints, `data` always includes:

- `items`
- `page`
- `page_size`
- `total`
- `total_pages`
- `has_next`

Validation:

- `page >= 1`
- `1 <= page_size <= 100`

If invalid, API returns `400 BAD_REQUEST` with `field` set to `page` or `page_size`.

## Challenge Endpoints

All routes are authenticated.

### `GET /api/challenges`

Query:

- `page` (default `1`)
- `page_size` (default `20`)

Item fields:

- `id`, `slug`, `title`, `description`, `kind`, `visibility`, `starts_at`, `ends_at`, `is_active`
- `participant_count`
- `joined`

Example:

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": 1,
        "slug": "7-day-workout-streak",
        "title": "7-day Workout Streak",
        "description": "Complete at least one workout check-in each day for 7 days.",
        "kind": "WORKOUT_STREAK",
        "visibility": "PUBLIC",
        "starts_at": "2026-03-26T00:00:00Z",
        "ends_at": "2026-04-02T00:00:00Z",
        "is_active": true,
        "participant_count": 5,
        "joined": true
      }
    ],
    "page": 1,
    "page_size": 20,
    "total": 3,
    "total_pages": 1,
    "has_next": false
  }
}
```

### `POST /api/challenges/:id/join`

Behavior:

- `404 CHALLENGE_NOT_FOUND` if challenge does not exist
- `400 CHALLENGE_INACTIVE | CHALLENGE_NOT_STARTED | CHALLENGE_ENDED` for invalid challenge state
- Idempotent:
  - first join succeeds
  - repeated joins (including fast duplicate requests) return success with message `Already joined.`

Example success:

```json
{
  "success": true,
  "message": "Already joined.",
  "data": {
    "challenge_id": 1,
    "joined": true,
    "participant_count": 5
  }
}
```

### `POST /api/challenges/:id/checkin`

Body:

```json
{
  "value": 1,
  "note": "optional"
}
```

Rules:

- `value` defaults to `1`
- `value >= 0`, else `400 BAD_REQUEST` with `field=value`
- user must be joined, else `403 CHALLENGE_JOIN_REQUIRED`
- challenge must be active and within time range
- upsert key: `(challenge_id, user_id, checkin_date_utc)`

Example success:

```json
{
  "success": true,
  "message": "Check-in recorded.",
  "data": {
    "challenge_id": 1,
    "checkin_date": "2026-04-01",
    "value": 1,
    "streak_days": 6,
    "total_value": 6
  }
}
```

### `GET /api/challenges/:id/progress`

Returns:

- `challenge_id`
- `joined`
- `checkin_days`
- `total_value`
- `recent_checkins` (last 14, `checkin_date DESC`)
- `participant_count`

If not joined:

- `joined=false`
- `checkin_days=0`
- `total_value=0`
- `recent_checkins=[]`

### `GET /api/challenges/:id/leaderboard`

Query:

- `page` (default `1`)
- `page_size` (default `20`)

Entry fields:

- `rank` (global rank across full result set)
- `user_id`, `first_name`, `last_name`, `profile_picture_url`
- `checkin_days`, `total_value`, `last_checkin_date`

Tie-break rules (stable ordering):

1. `checkin_days DESC`
2. `total_value DESC`
3. `last_checkin_date DESC`
4. `user_id ASC`

## Community Reliability Notes

- Forum and comment pagination now enforce `page/page_size` bounds with deterministic `BAD_REQUEST`.
- Post/comment reaction `PUT` + `DELETE` are idempotent and deterministic under duplicate requests.
- Nearby route requires user location; missing location returns `NEARBY_LOCATION_REQUIRED`.
- Community identity payloads used by Nearby, Requests, Connections, and Chats expose root-level `first_name`, `last_name`, `profile_picture_url`, and `role` where the row represents another user.
- Pending outgoing connection requests can be cancelled with `DELETE /api/connections/:user_id/request`; only the original sender of a `PENDING` request may cancel.

## Error Codes (Final)

Challenge:

- `CHALLENGE_NOT_FOUND` (404)
- `CHALLENGE_INACTIVE` (400)
- `CHALLENGE_NOT_STARTED` (400)
- `CHALLENGE_ENDED` (400)
- `CHALLENGE_JOIN_REQUIRED` (403)
- `CHALLENGE_JOIN_FAILED` (500)
- `CHALLENGE_CHECKIN_FAILED` (500)
- `CHALLENGE_LIST_FAILED` (500)
- `CHALLENGE_PROGRESS_FAILED` (500)
- `CHALLENGE_LEADERBOARD_FAILED` (500)

Community/Nearby (used by current Community V4 flows):

- `FORUM_NOT_FOUND` (404)
- `POST_NOT_FOUND` (404)
- `COMMENT_NOT_FOUND` (404)
- `FORUM_LIST_FAILED` (500)
- `POST_CREATE_FAILED` (500)
- `COMMENT_CREATE_FAILED` (500)
- `NEARBY_LOCATION_REQUIRED` (400)
- `NEARBY_INVALID_ROLE` (400)
- `NEARBY_SEARCH_FAILED` (500)

Common:

- `BAD_REQUEST` (400)
- `AUTH_ACCESS_TOKEN_MISSING` (401)
- `AUTH_ACCESS_TOKEN_INVALID` (401)
- `AUTH_ACCESS_TOKEN_EXPIRED` (401)

## Seed Behavior

Seed file: `db/seed/dev_seed.sql`

Guaranteed idempotent behavior:

- Challenge catalog upsert by `slug`
- Forum inserts by natural-key (`name`) checks
- Participant/checkin reruns do not duplicate records
- Safe when user count is low (seeds up to available users, max 5)

Demo entities:

- Challenges:
  - `7-day Workout Streak`
  - `Daily Nutrition Logging`
  - `10k Steps Daily`
- Forums:
  - `General Fitness`
  - `Nutrition Tips`
  - `Weekly Challenge`

## Swagger

`swag` CLI was not available in the current environment at validation time, so swagger regeneration is pending.

Swagger generation command:

```bash
swag init -g main.go -o docs
```
