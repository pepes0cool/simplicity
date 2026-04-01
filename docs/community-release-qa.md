# Community + Challenge Release QA Checklist

Run this checklist against a seeded dev environment using authenticated mobile/app sessions.

## 1) Forum Empty -> Create Post -> Comment -> React/Unreact

- Open Community > Forum tab.
- Select a forum with no posts (or create a new empty forum in dev).
- Create a post with title + content.
- Open the post detail/comments sheet.
- Add one comment.
- React `LIKE` on the post, then switch to `DISLIKE`, then unreact.
- React `LIKE` on the comment, then unreact.

Expected:

- Post and comment appear immediately after submit.
- Duplicate taps while loading do not create duplicate post/comment/reaction.
- Reaction counters remain consistent when switching like/dislike and when unreacting.
- Pagination metadata remains valid (`has_next` toggles correctly).

## 2) Nearby Without Location -> Location Error

- Use an account with missing location.
- Open Community > Nearby tab.

Expected:

- API returns a user-safe location-required message.
- UI shows a clear actionable error (`update location and retry`).

## 3) Update Location -> Nearby Loads -> Send Request

- Set location for the same account.
- Refresh Nearby tab.
- Send a connection request to one nearby user.

Expected:

- Nearby list loads with deterministic statuses.
- Sent request changes target row status to pending outgoing.
- Duplicate taps on request button do not send duplicate requests.

## 4) Requests Tab Accept/Reject Updates State

- Sign in as a target user that has incoming requests.
- Open Community > Requests tab.
- Accept one request, reject another.

Expected:

- Accept/reject actions are single-flight (no duplicate API calls on rapid taps).
- Item states update correctly after action.
- Nearby/request lists remain consistent after refresh.

## 5) Challenges List -> Join -> Checkin -> Leaderboard Rank Changes

- Open Challenge section in Community tab.
- Load challenge list.
- Join one active challenge.
- Submit check-in.
- Open progress and leaderboard for that challenge.

Expected:

- Join is idempotent (`Already joined.` on repeat).
- Same-day repeated check-in updates value/note without duplicate day rows.
- Progress shows updated `checkin_days`, `total_value`, and recent check-ins.
- Leaderboard ordering follows:
  1. `checkin_days DESC`
  2. `total_value DESC`
  3. `last_checkin_date DESC`
  4. `user_id ASC`

## 6) App Restart Retains Server State

- Force close app.
- Re-open and sign in again.
- Revisit Forum, Nearby, Requests, and Challenge screens.

Expected:

- Previously created content/actions remain persisted.
- Join/checkin/reaction/request states match server state after restart.
- No unexpected duplicate data appears after refresh.
