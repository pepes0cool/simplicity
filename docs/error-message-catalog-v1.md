# Error Message Catalog V1

## Purpose

This document defines the first stable error-message contract for the Simplicity backend and mobile app.

Goals:

- Keep all user-facing error messages in English.
- Prevent raw infrastructure or database errors from leaking to the UI.
- Make backend and frontend behavior predictable through stable `error_code` values.
- Keep messages short, direct, and action-oriented.
- Support future notification, reminder, community, and nearby features without rewriting the error system.

## Scope

This catalog covers:

- Backend API errors
- Frontend form-validation errors
- Upload and media errors
- Authentication and session errors
- Workout and nutrition flows
- Community, forum, and nearby flows

This catalog does not cover:

- Analytics events
- Internal logs
- Developer-only debug traces

## Global Rules

1. All user-facing error text must be English.
2. Never return raw DB, SQL, Redis, storage, or provider errors to the client.
3. Every API failure should return a stable `error_code`.
4. The `message` field must be safe to show directly in the UI.
5. Use `field` only for field-specific validation failures.
6. Use `retryable=true` only when retrying the same action may reasonably succeed.
7. Client code should branch on `error_code`, not by parsing free-form text.

## Standard Error Response Shape

```json
{
  "success": false,
  "error_code": "AUTH_PASSWORD_INCORRECT",
  "message": "Incorrect password.",
  "field": "password",
  "retryable": false,
  "request_id": "optional-request-id"
}
```

Recommended fields:

- `success`: always `false` for errors
- `error_code`: stable machine-readable code
- `message`: English user-facing message
- `field`: optional field name such as `email`, `password`, `otp`
- `retryable`: optional boolean
- `request_id`: optional tracing id

## HTTP Status Guidelines

| Status | When to use |
| --- | --- |
| `400` | Invalid payload, malformed query, missing required parameter |
| `401` | Missing auth, invalid token, expired token, invalid OTP |
| `403` | Authenticated but not allowed to perform the action |
| `404` | Target resource does not exist or is not visible to the user |
| `409` | State conflict, duplicate request, already active session |
| `413` | Uploaded file too large |
| `415` | Unsupported file type |
| `422` | Syntactically valid request but semantically invalid input |
| `429` | Rate-limited action |
| `500` | Internal server error |
| `502` | Upstream provider error |
| `503` | Service unavailable or dependency unavailable |

## Message Style Rules

Use:

- "Email does not exist."
- "Incorrect password."
- "Verification code has expired."
- "You need to set your location before searching nearby users."

Avoid:

- "sql: no rows in result set"
- "pq: duplicate key value violates unique constraint"
- "Wrong Email or Password"
- "Something went wrong bro"

## Client-Side Validation Messages

These should be used by Flutter forms before the request is sent.

| Error code | Field | Message |
| --- | --- | --- |
| `VALIDATION_EMAIL_REQUIRED` | `email` | `Email is required.` |
| `VALIDATION_EMAIL_INVALID` | `email` | `Enter a valid email address.` |
| `VALIDATION_EMAIL_SPACES_NOT_ALLOWED` | `email` | `Email cannot contain spaces.` |
| `VALIDATION_PASSWORD_REQUIRED` | `password` | `Password is required.` |
| `VALIDATION_PASSWORD_TOO_SHORT` | `password` | `Password must be at least 8 characters.` |
| `VALIDATION_PASSWORD_WEAK` | `password` | `Password must include letters, numbers, and a special character.` |
| `VALIDATION_PASSWORD_SPACES_NOT_ALLOWED` | `password` | `Password cannot contain spaces.` |
| `VALIDATION_CONFIRM_PASSWORD_MISMATCH` | `confirm_password` | `Passwords do not match.` |
| `VALIDATION_FIRST_NAME_REQUIRED` | `first_name` | `First name is required.` |
| `VALIDATION_LAST_NAME_REQUIRED` | `last_name` | `Last name is required.` |
| `VALIDATION_NAME_INVALID` | `first_name,last_name` | `Use letters only.` |
| `VALIDATION_GENDER_REQUIRED` | `gender` | `Please select a gender.` |
| `VALIDATION_DATE_OF_BIRTH_REQUIRED` | `date_of_birth` | `Please select your date of birth.` |
| `VALIDATION_WEIGHT_REQUIRED` | `weight_kg` | `Weight is required.` |
| `VALIDATION_WEIGHT_OUT_OF_RANGE` | `weight_kg` | `Enter a weight between 30 and 300 kg.` |
| `VALIDATION_HEIGHT_REQUIRED` | `height_cm` | `Height is required.` |
| `VALIDATION_HEIGHT_OUT_OF_RANGE` | `height_cm` | `Enter a height between 120 and 250 cm.` |
| `VALIDATION_GOALS_REQUIRED` | `goals` | `Select at least one goal.` |
| `VALIDATION_OTP_REQUIRED` | `otp` | `Enter the 6-digit verification code.` |
| `VALIDATION_OTP_INVALID_LENGTH` | `otp` | `Verification code must be 6 digits.` |

## API Error Catalog

### Common and infrastructure

| Error code | Status | Message | Retryable |
| --- | --- | --- | --- |
| `BAD_REQUEST` | `400` | `The request is invalid.` | `false` |
| `UNAUTHORIZED` | `401` | `You need to sign in to continue.` | `false` |
| `FORBIDDEN` | `403` | `You do not have permission to perform this action.` | `false` |
| `RESOURCE_NOT_FOUND` | `404` | `The requested resource was not found.` | `false` |
| `RATE_LIMITED` | `429` | `Too many requests. Please try again later.` | `true` |
| `INTERNAL_SERVER_ERROR` | `500` | `Something went wrong on our side. Please try again later.` | `true` |
| `SERVICE_UNAVAILABLE` | `503` | `This service is temporarily unavailable.` | `true` |
| `NETWORK_TIMEOUT` | `503` | `The request timed out. Please try again.` | `true` |
| `UPSTREAM_SERVICE_ERROR` | `502` | `A dependent service failed to respond properly.` | `true` |

### Authentication and session

| Error code | Status | Field | Message | Retryable |
| --- | --- | --- | --- | --- |
| `AUTH_EMAIL_NOT_FOUND` | `401` | `email` | `Email does not exist.` | `false` |
| `AUTH_PASSWORD_INCORRECT` | `401` | `password` | `Incorrect password.` | `false` |
| `AUTH_INVALID_CREDENTIALS` | `401` |  | `Email or password is incorrect.` | `false` |
| `AUTH_ACCESS_TOKEN_MISSING` | `401` |  | `You need to sign in to continue.` | `false` |
| `AUTH_ACCESS_TOKEN_INVALID` | `401` |  | `Your session is invalid. Please sign in again.` | `false` |
| `AUTH_ACCESS_TOKEN_EXPIRED` | `401` |  | `Your session has expired. Please sign in again.` | `false` |
| `AUTH_REFRESH_TOKEN_INVALID` | `401` |  | `Refresh token is invalid or expired.` | `false` |
| `AUTH_REFRESH_TOKEN_REVOKED` | `401` |  | `This session is no longer valid. Please sign in again.` | `false` |
| `AUTH_REFRESH_TOKEN_ROTATED` | `401` |  | `This session has been replaced by a newer login.` | `false` |
| `AUTH_USER_NOT_FOUND` | `401` |  | `Account was not found.` | `false` |
| `AUTH_LOGOUT_FAILED` | `500` |  | `Unable to sign out right now. Please try again.` | `true` |

### Signup, email check, and OTP

| Error code | Status | Field | Message | Retryable |
| --- | --- | --- | --- | --- |
| `SIGNUP_EMAIL_ALREADY_REGISTERED` | `409` | `email` | `This email is already registered.` | `false` |
| `SIGNUP_EMAIL_AVAILABLE` | `200` | `email` | `Email is available.` | `false` |
| `SIGNUP_OTP_SEND_FAILED` | `500` |  | `Unable to send the verification code right now.` | `true` |
| `SIGNUP_OTP_RATE_LIMITED` | `429` |  | `You have requested too many verification codes. Please wait and try again.` | `true` |
| `OTP_INVALID` | `401` | `otp` | `Verification code is invalid.` | `false` |
| `OTP_EXPIRED` | `401` | `otp` | `Verification code has expired.` | `false` |
| `OTP_EMAIL_MISMATCH` | `401` | `email` | `Verification request does not match this email.` | `false` |
| `OTP_ALREADY_USED` | `409` | `otp` | `Verification code has already been used.` | `false` |
| `SIGNUP_ACCOUNT_CREATION_FAILED` | `500` |  | `Unable to create your account right now.` | `true` |
| `SIGNUP_AUTO_LOGIN_FAILED` | `500` |  | `Your email was verified, but automatic sign-in failed. Please sign in manually.` | `false` |

### Google authentication

| Error code | Status | Message | Retryable |
| --- | --- | --- | --- |
| `GOOGLE_AUTH_CANCELLED` | `400` | `Google sign-in was cancelled.` | `true` |
| `GOOGLE_AUTH_INVALID_STATE` | `401` | `Google sign-in could not be verified. Please try again.` | `true` |
| `GOOGLE_AUTH_EXCHANGE_FAILED` | `502` | `Google sign-in failed during token exchange.` | `true` |
| `GOOGLE_AUTH_EMAIL_NOT_VERIFIED` | `403` | `Your Google email must be verified before you can continue.` | `false` |
| `GOOGLE_SIGNUP_TOKEN_INVALID` | `400` | `Google sign-up session is invalid. Please start again.` | `false` |
| `GOOGLE_SIGNUP_FAILED` | `500` | `Unable to complete Google sign-up right now.` | `true` |

### User profile and account

| Error code | Status | Field | Message | Retryable |
| --- | --- | --- | --- | --- |
| `PROFILE_NOT_FOUND` | `404` |  | `Profile was not found.` | `false` |
| `PROFILE_UPDATE_FORBIDDEN` | `403` |  | `You are not allowed to update this profile.` | `false` |
| `PROFILE_UPDATE_FAILED` | `500` |  | `Unable to update your profile right now.` | `true` |
| `ACCOUNT_DELETE_FORBIDDEN` | `403` |  | `You are not allowed to delete this account.` | `false` |
| `ACCOUNT_DELETE_FAILED` | `500` |  | `Unable to delete the account right now.` | `true` |

### File upload and image handling

| Error code | Status | Field | Message | Retryable |
| --- | --- | --- | --- | --- |
| `UPLOAD_FILE_REQUIRED` | `400` | `file` | `Please select a file.` | `false` |
| `UPLOAD_FILE_EMPTY` | `400` | `file` | `Selected file is empty.` | `false` |
| `UPLOAD_FILE_TYPE_UNSUPPORTED` | `415` | `file` | `This file type is not supported.` | `false` |
| `UPLOAD_FILE_TOO_LARGE` | `413` | `file` | `The selected file is too large.` | `false` |
| `UPLOAD_TYPE_INVALID` | `400` | `upload_type` | `Upload type is invalid.` | `false` |
| `UPLOAD_PRESIGNED_URL_FAILED` | `500` |  | `Unable to prepare the upload right now.` | `true` |
| `UPLOAD_BINARY_FAILED` | `503` |  | `Upload failed. Please try again.` | `true` |
| `IMAGE_PROXY_SOURCE_REQUIRED` | `400` | `source` | `Image source is required.` | `false` |
| `IMAGE_PROXY_SOURCE_INVALID` | `400` | `source` | `Image source is invalid.` | `false` |
| `IMAGE_PROXY_SOURCE_FORBIDDEN` | `403` | `source` | `This image source is not allowed.` | `false` |

### Exercises and food search

| Error code | Status | Message | Retryable |
| --- | --- | --- | --- |
| `EXERCISE_NOT_FOUND` | `404` | `Exercise was not found.` | `false` |
| `EXERCISE_IMAGES_NOT_FOUND` | `404` | `Exercise images were not found.` | `false` |
| `EXERCISE_SEARCH_UNAVAILABLE` | `503` | `Exercise search is temporarily unavailable.` | `true` |
| `EXERCISE_SEARCH_FAILED` | `500` | `Unable to search exercises right now.` | `true` |
| `FOOD_SEARCH_FAILED` | `500` | `Unable to search foods right now.` | `true` |
| `FOOD_NOT_FOUND` | `404` | `Food item was not found.` | `false` |

### Workout

| Error code | Status | Message | Retryable |
| --- | --- | --- | --- |
| `WORKOUT_NOT_FOUND` | `404` | `Workout was not found.` | `false` |
| `WORKOUT_CREATE_FAILED` | `500` | `Unable to create the workout right now.` | `true` |
| `WORKOUT_PUBLISH_FORBIDDEN` | `403` | `Only trainers can publish workouts.` | `false` |
| `WORKOUT_ASSIGN_FORBIDDEN` | `403` | `You are not allowed to assign workouts to this user.` | `false` |
| `WORKOUT_CREATED_FOR_SELF_NOT_ALLOWED` | `400` | `You cannot assign a workout to yourself.` | `false` |
| `WORKOUT_INVALID_REP_RANGE` | `422` | `Minimum reps cannot be greater than maximum reps.` | `false` |
| `WORKOUT_LIST_FAILED` | `500` | `Unable to load workouts right now.` | `true` |
| `WORKOUT_ACTIVE_SESSION_EXISTS` | `409` | `You already have an active workout session.` | `false` |
| `WORKOUT_SESSION_NOT_FOUND` | `404` | `Workout session was not found.` | `false` |
| `WORKOUT_SESSION_IN_PROGRESS` | `409` | `This workout session is still in progress.` | `false` |
| `WORKOUT_SESSION_FINISH_FAILED` | `500` | `Unable to finish the workout session right now.` | `true` |
| `WORKOUT_LOG_SET_FAILED` | `500` | `Unable to save this set right now.` | `true` |
| `WORKOUT_HISTORY_NOT_FOUND` | `404` | `Workout history was not found.` | `false` |

### Nutrition and meal plans

| Error code | Status | Message | Retryable |
| --- | --- | --- | --- |
| `MEAL_PLAN_NOT_FOUND` | `404` | `Meal plan was not found.` | `false` |
| `MEAL_PLAN_CREATE_FORBIDDEN` | `403` | `You are not allowed to create this meal plan.` | `false` |
| `MEAL_PLAN_VIEW_FORBIDDEN` | `403` | `You do not have permission to view this meal plan.` | `false` |
| `MEAL_PLAN_CREATE_FAILED` | `500` | `Unable to create the meal plan right now.` | `true` |
| `MEAL_PLAN_LIST_FAILED` | `500` | `Unable to load meal plans right now.` | `true` |
| `MEAL_PLAN_APPLY_INVALID_DATE` | `400` | `Start date is invalid. Use YYYY-MM-DD.` | `false` |
| `MEAL_PLAN_APPLY_FAILED` | `500` | `Unable to apply this meal plan right now.` | `true` |
| `NUTRITION_DIARY_INVALID_DATE` | `400` | `Date is invalid. Use YYYY-MM-DD.` | `false` |
| `NUTRITION_DIARY_LOAD_FAILED` | `500` | `Unable to load the nutrition diary right now.` | `true` |
| `NUTRITION_LOG_CREATE_FAILED` | `500` | `Unable to log this food right now.` | `true` |
| `NUTRITION_LOG_ALREADY_CONSUMED` | `409` | `This planned meal has already been logged.` | `false` |
| `NUTRITION_LOG_NOT_FOUND` | `404` | `Planned meal was not found.` | `false` |
| `PHOTO_ANALYSIS_FILE_REQUIRED` | `400` | `Please select a food photo.` | `false` |
| `PHOTO_ANALYSIS_FILE_EMPTY` | `400` | `Uploaded photo is empty.` | `false` |
| `PHOTO_ANALYSIS_UNAVAILABLE` | `503` | `Photo analysis is temporarily unavailable.` | `true` |
| `PHOTO_ANALYSIS_FAILED` | `502` | `Unable to analyze the photo right now.` | `true` |
| `PHOTO_ANALYSIS_LOOKUP_FAILED` | `500` | `Unable to match the analyzed photo to food candidates.` | `true` |

### Community, forums, and nearby

| Error code | Status | Message | Retryable |
| --- | --- | --- | --- |
| `FORUM_NOT_FOUND` | `404` | `Forum was not found.` | `false` |
| `FORUM_CREATE_FORBIDDEN` | `403` | `Only admins can create forums.` | `false` |
| `FORUM_UPDATE_FORBIDDEN` | `403` | `Only admins can update forums.` | `false` |
| `FORUM_DELETE_FORBIDDEN` | `403` | `Only admins can delete forums.` | `false` |
| `FORUM_LIST_FAILED` | `500` | `Unable to load forums right now.` | `true` |
| `POST_NOT_FOUND` | `404` | `Post was not found.` | `false` |
| `POST_CREATE_FAILED` | `500` | `Unable to create the post right now.` | `true` |
| `COMMENT_NOT_FOUND` | `404` | `Comment was not found.` | `false` |
| `COMMENT_CREATE_FAILED` | `500` | `Unable to create the comment right now.` | `true` |
| `NEARBY_LOCATION_REQUIRED` | `400` | `You need to set your location before searching nearby users.` | `false` |
| `NEARBY_INVALID_ROLE` | `400` | `Selected role filter is invalid.` | `false` |
| `NEARBY_SEARCH_FAILED` | `500` | `Unable to search nearby users right now.` | `true` |

### Connection and sharing flows

| Error code | Status | Message | Retryable |
| --- | --- | --- | --- |
| `CONNECTION_REQUEST_ALREADY_EXISTS` | `409` | `A connection request already exists.` | `false` |
| `CONNECTION_ALREADY_ACTIVE` | `409` | `You are already connected.` | `false` |
| `CONNECTION_REQUEST_NOT_FOUND` | `404` | `Connection request was not found.` | `false` |
| `CONNECTION_REQUEST_FORBIDDEN` | `403` | `You are not allowed to manage this connection request.` | `false` |
| `SHARE_WORKOUT_FORBIDDEN` | `403` | `You are not allowed to share this workout with this user.` | `false` |
| `SHARE_MEAL_PLAN_FORBIDDEN` | `403` | `You are not allowed to share this meal plan with this user.` | `false` |

## Backend Cleanup Required Before Adoption

These current behaviors should be replaced by the catalog above:

- Login must not return raw DB errors for missing email.
- Nearby search should not use `GET` with JSON body.
- Forum post and comment creation must derive `user_id` from auth token, not request body.
- Forum list and forum-post pagination must use valid defaults and return proper `400`, not `500`.
- Generic `errorResponse(err)` should not be returned directly for user-facing paths.

## Frontend Handling Rules

1. Show server `message` directly when `error_code` is known and trusted.
2. For field-specific errors, bind the message to the matching input.
3. Use popup dialogs only for blocking failures.
4. Use inline field errors for validation, login, signup, OTP, and profile forms.
5. Use snackbars for lightweight action failures such as retryable uploads or apply-meal-plan failures.

## Rollout Plan

1. Add `error_code`, `message`, `field`, and `retryable` to backend responses.
2. Replace raw `errorResponse(err)` on user-facing endpoints with mapped catalog errors.
3. Update Flutter error parsing to prefer `error_code` over free-form message parsing.
4. Migrate high-risk flows first:
   - login
   - signup and OTP
   - refresh and logout
   - upload
   - nearby
   - forum
5. Expand the catalog only by adding new stable codes, not by changing old meanings.
