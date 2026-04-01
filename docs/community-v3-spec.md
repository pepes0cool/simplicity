# Community V3 API Contract

This document captures Sprint 3 API additions for Community V3 foundation.

## 1) Reactions endpoints

New routes:

- `PUT /api/post/:post_id/reaction`
- `DELETE /api/post/:post_id/reaction`
- `PUT /api/comment/:comment_id/reaction`
- `DELETE /api/comment/:comment_id/reaction`

### PUT request body

```json
{
  "reaction": "LIKE"
}
```

Allowed values: `LIKE`, `DISLIKE`.

### Behavior

- If the user has no existing reaction for that target: insert reaction.
- If the user sends the same reaction again: idempotent (counts do not increase again).
- If the user switches reaction type: existing reaction updates and counts are adjusted.
- `DELETE` removes the current user's reaction if present.

### Response format

All reaction routes return `ResponseAPI`:

```json
{
  "success": true,
  "message": "Reaction updated successfully.",
  "data": {
    "target_type": "POST",
    "target_id": 123,
    "user_reaction": "LIKE",
    "like_count": 10,
    "dislike_count": 2
  }
}
```

`user_reaction` is nullable (`null`) after unreact.

## 2) List payload additions: `user_reaction`

Updated routes:

- `GET /api/forum/:forum_id/posts`
- `GET /api/post/:post_id/comments`

Each returned item now includes:

- `user_reaction` (`LIKE`, `DISLIKE`, or `null` for current user)

Other relevant fields in post/comment list items include:

- `like_count`
- `dislike_count`
- `images` as URL array

## 3) Community media upload support

`GET /api/get_upload_url` now accepts additional `upload_type` values:

- `community_post`
- `community_comment`

Object key conventions:

- `community_post` → `user/{id}/community/posts/{timestamp}_{filename}`
- `community_comment` → `user/{id}/community/comments/{timestamp}_{filename}`

MIME whitelist remains unchanged from existing upload flow.

## 4) Compatibility notes

- Existing `ResponseAPI` envelope is unchanged.
- No challenge backend, reactions leaderboard, or media processing workflow was added in this sprint.

## 5) Swagger artifact status

Swagger CLI (`swag`) is not installed in this environment, so `docs/swagger.json`, `docs/swagger.yaml`, and `docs/docs.go` were **not regenerated** in this sprint. This file serves as the authoritative Sprint 3 contract delta.

