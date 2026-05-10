# Mobile CI/CD

This repository now has dedicated GitHub Actions workflows for the Flutter app in `simplicity_mobile/`.

## Workflows

- `Mobile CI`: runs on pushes and pull requests touching `simplicity_mobile/`.
  - `flutter pub get`
  - `flutter analyze`
  - `flutter test --reporter expanded`
- `Mobile Release Artifacts`: runs on pushes to `main` touching `simplicity_mobile/`, and can also be started manually with `workflow_dispatch`.
  - Builds Android `app-release.aab`
  - Builds Android `app-release.apk`
  - Builds iOS `Runner.app.zip` without code signing
  - Uploads all generated artifacts to the GitHub Actions run

## Required repository variables

Set these in GitHub `Settings -> Secrets and variables -> Actions -> Variables`.

- `MOBILE_API_HOST`
  - Required.
  - Example: `https://api.simplicityfitness.site`
- `GOOGLE_AUTH_API_HOST`
  - Optional.
  - Defaults to `MOBILE_API_HOST` when omitted.
- `GOOGLE_AUTH_CLIENT_URL`
  - Optional.
  - Defaults to `simplicitymobile://callback` when omitted.

## Optional Android signing secrets

Set these in GitHub `Settings -> Secrets and variables -> Actions -> Secrets` to produce Android release artifacts with the real release keystore. When omitted, the workflow falls back to the current debug-sign release configuration so the build still succeeds.

- `ANDROID_KEYSTORE_BASE64`
  - Base64-encoded `.jks` or `.keystore` file contents.
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_PASSWORD`
- `ANDROID_KEY_ALIAS`

Example command to prepare the base64 value locally:

```bash
base64 -i upload-keystore.jks | pbcopy
```

## Current iOS scope

The iOS workflow currently verifies a release build and uploads an unsigned `Runner.app.zip` artifact. It does not publish to TestFlight or the App Store yet, because that still needs Apple signing assets and distribution credentials.

## Manual release run

Use `Actions -> Mobile Release Artifacts -> Run workflow` when you want to rebuild mobile artifacts without waiting for another merge to `main`. You can optionally override:

- `api_host`
- `google_auth_client_url`
