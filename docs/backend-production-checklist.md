# Backend Production Checklist

This backend no longer requires a committed `app.env` file in the image or repository. Supply runtime configuration through the process environment or `docker compose --env-file /secure/path/to/backend.env`.

## Required on every VPS deployment

- `DB_DRIVER`
- `DB_SOURCE`
- `SERVER_ADDRESS`
- `TOKEN_SYMMETRIC_KEY` with at least 32 characters
- `ACCESS_TOKEN_DURATION`
- `REFRESH_TOKEN_DURATION`
- `REDIS_URL`
- `MEILI_MASTER_KEY`
- `R2_ACCESS_KEY_ID`
- `R2_SECRET_ACCESS_KEY`
- `R2_APP_BUCKET`
- `R2_PUBLIC_DOMAIN`
- `R2_API`
- one email provider config:
  - Resend: `RESEND_API_KEY`, `RESEND_FROM_EMAIL`, `RESEND_NAME`
  - or SMTP: `EMAIL_SENDER_NAME`, `SMTP_HOST`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`

## Usually required in compose-based deployments

- `DB_NAME`
- `DB_USER`
- `DB_PASSWORD`

## Optional but feature-gating

- `GOOGLE_CLIENT_ID`
- `GOOGLE_CLIENT_SECRET`
- `GOOGLE_REDIRECT_URL`
- `CLIENT_URL`
- `INFERENCE_SERVICE_URL`
- `WORKOUT_SERVICE_URL`
- `WORKOUT_PUBLIC_URL`
- `ENABLE_STARTUP_SEED` (should stay `false` in production)
- `RUN_DB_MIGRATIONS` (defaults to `true`; only disable if migrations are run externally)

## Google OAuth assumptions

- `CLIENT_URL` is the single allowed client callback base. For the current mobile app this should stay `simplicitymobile://callback`.
- The mobile app's `GOOGLE_AUTH_CLIENT_URL` must match backend `CLIENT_URL`.
- `GOOGLE_REDIRECT_URL` must be the public backend callback URL registered with Google, for example `https://api.example.com/auth/google/callback`.
- The backend now rejects `client_url` query values that do not match configured `CLIENT_URL`.

## Workout tracking assumptions

- `WORKOUT_SERVICE_URL` is the backend-to-service URL used for login/session proxy calls.
- `WORKOUT_PUBLIC_URL` is what gets returned to mobile clients for direct live workout WebSocket access.
- If mobile devices cannot directly reach `WORKOUT_SERVICE_URL`, set `WORKOUT_PUBLIC_URL` to the externally reachable host.
- If `WORKOUT_PUBLIC_URL` is empty, live workout URLs fall back to `WORKOUT_SERVICE_URL`.

## Notifications status

- Current backend support is inbox storage plus device token registration/deactivation.
- There is no push delivery provider integration in this repo yet.
- As deployed today, notifications are inbox-ready, not true end-to-end push-ready.

## Startup behavior

- Migrations run automatically by default.
- Seed import is disabled by default and must remain disabled in production.
- Do not log raw `DB_SOURCE`, API keys, SMTP passwords, OAuth secrets, or R2 credentials.
