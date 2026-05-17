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
- `PUSH_DELIVERY_MODE`:
  - `disabled` or empty: inbox only
  - `log`: logs push fan-out attempts without calling a provider
  - `webhook`: POSTs notification payloads to your configured push bridge
- `PUSH_WEBHOOK_URL` when `PUSH_DELIVERY_MODE=webhook`
- `PUSH_WEBHOOK_AUTH_TOKEN` optional bearer token for the webhook
- `PUSH_WEBHOOK_TIMEOUT` optional duration such as `5s`
- `FIREBASE_PROJECT_ID` optional explicit Firebase project id for the built-in FCM bridge
- `FIREBASE_CREDENTIALS_FILE` optional path to a Firebase service-account JSON file
- `FCM_ANDROID_CHANNEL_ID` optional Android notification channel id to attach to outgoing FCM pushes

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

- Current backend support includes inbox storage, device token registration/deactivation, and best-effort push fan-out.
- This repo now includes a built-in FCM bridge endpoint at `POST /internal/push/fcm`.
- For Android push delivery, set `PUSH_DELIVERY_MODE=webhook` and point `PUSH_WEBHOOK_URL` to your own backend, for example `https://api.example.com/internal/push/fcm`.
- Protect that internal route with `PUSH_WEBHOOK_AUTH_TOKEN`, and send the same bearer token from the webhook caller.
- The bridge uses Firebase Admin SDK credentials from `FIREBASE_CREDENTIALS_FILE` or `GOOGLE_APPLICATION_CREDENTIALS`.
- Invalid or unregistered FCM tokens are deactivated in `device_push_tokens` after a failed send response.
- If no push delivery mode is configured, notifications remain inbox-only.

## Startup behavior

- Migrations run automatically by default.
- Seed import is disabled by default and must remain disabled in production.
- To apply the idempotent Community + Challenge demo seed intentionally, run a one-off command against the deployed environment: `go run main.go seed-community` or the built container binary with `seed-community`.
- Do not log raw `DB_SOURCE`, API keys, SMTP passwords, OAuth secrets, or R2 credentials.
