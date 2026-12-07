# Setup — Google Cloud + Flutter + Android OAuth + SHA-1 + APK + phone install

This source has **NOT TESTED** status in `NOT_TESTED.md`. Commands below are instructions, not output from commands run in this environment.

## 0. Requirements for the app builder

- Flutter stable SDK with Android support; Java 17; Android SDK; Android SDK Build-Tools; `keytool` (included with Java); an Android phone or emulator.
- No Android SDK is needed **on the phone**. The final phone user only needs a correctly built APK and Google account access to a YouTube channel.
- This project is **mobile only**. Do not configure a laptop/server/cloud backend.
- App package name: `com.example.youtubecommentreplier`.
- Build-time Android OAuth client ID env var: `GOOGLE_ANDROID_CLIENT_ID`. This is not an API key and not a client secret.
- Register **package name + SHA-1** in Google Cloud for every signing key used (debug, release/upload, Google Play app-signing if applicable).

If generated Android Gradle wrapper files are missing in a source-only checkout, run `flutter create . --platforms=android --project-name youtube_comment_replier --org com.example`, then re-apply/verify the included Android patches, `applicationId`, permissions, and Foreground Service. Confirm `applicationId` remains `com.example.youtubecommentreplier`, not an automatically generated underscore package.

## 1. Create Google Cloud project

1. Open Google Cloud Console.
2. Create or select a project.
3. Enable **YouTube Data API v3** in **APIs & Services**.
4. Configure **OAuth consent screen**:
   - app name;
   - user support email;
   - audience: Internal or External as appropriate;
   - contact email;
   - developer/domain accuracy requirements shown by Google;
   - add test users while unverified;
   - check current verification requirements.
5. Request only this scope:

   ```text
   https://www.googleapis.com/auth/youtube.force-ssl
   ```

   Do not add extra Google scopes. Grant only required YouTube permission in app.

## 2. Create Android OAuth 2.0 client

1. **APIs & Services → Credentials → Create credentials → OAuth client ID.**
2. Application type: **Android**.
3. Package name:

   ```text
   com.example.youtubecommentreplier
   ```

4. SHA-1 certificate fingerprint for the **actual APK signing certificate**.
5. Create. Save the returned **Android OAuth client ID**, which normally looks like `PREFIX.apps.googleusercontent.com`.
6. **Do not create or embed a client secret.** An Android OAuth client does not need one for this flow. **Do not create or embed an API key.** This app has no user API key field.

### Debug SHA-1 on Windows PowerShell

Flutter debug Android apps use `%USERPROFILE%\.android\debug.keystore`. Alias `androiddebugkey`; store/key password for a Flutter-generated debug keystore is `android`. Run:

```powershell
keytool -list -v `
  -keystore "$env:USERPROFILE\.android\debug.keystore" `
  -alias androiddebugkey `
  -storepass android `
  -keypass android
```

Copy the `SHA1:` fingerprint. Create a separate Google Cloud Android client for this SHA-1 + package, or add it to a client created for debug if your console permits. Register **each** debug/release key SHA-1 that will run.

On macOS/Linux debug keystore:

```sh
keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
```

### Release SHA-1

For your own release keystore:

```powershell
keytool -list -v -keystore 'C:\secure\youtube-comment-replier-release.jks' -alias your-release-alias
```

Do not commit keystore/key.properties or passwords. Register release SHA-1. If Google Play App Signing is used, register Play Console app-signing SHA-1. If an upload key SHA-1 differs, register only what is required; register both upload and Play app-signing as applicable. Check current Google Play docs.

## 3. Build debug APK on a machine with Flutter + Android SDK

```powershell
Set-Location 'E:\OPEN CODE\youtube_comment_bot_android'
flutter pub get
flutter analyze
flutter test

$env:GOOGLE_ANDROID_CLIENT_ID = 'PREFIX.apps.googleusercontent.com'
flutter build apk --debug `
  --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

Replace `PREFIX.apps.googleusercontent.com` with the actual Android OAuth client ID. `GOOGLE_ANDROID_CLIENT_ID` must match an Android OAuth client whose SHA-1 matches this APK signature and package `com.example.youtubecommentreplier`. The app reads this value at **build time**, not from an in-app field. The app itself never asks for API key or client secret.

Expected output if commands actually succeed:

```text
build/app/outputs/flutter-apk/app-debug.apk
```

No APK path is claimed for this source handoff.

## 4. Install debug APK on phone

1. Build debug APK (with `GOOGLE_ANDROID_CLIENT_ID` already set for both Dart and Gradle):

```powershell
flutter build apk --debug `
  --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

2. Copy `build/app/outputs/flutter-apk/app-debug.apk` to phone, or use `flutter install`, or `adb install -r build/app/outputs/flutter-apk/app-debug.apk`.
3. On phone, allow **Install unknown apps** for the file manager/browser/app used to install.
4. Keep phone **on**, connected to **network**, app **not killed**, **not force-stopped**, and battery optimization from stopping it.
5. Sign in with Google and grant only requested YouTube permission.
6. Confirm auto-detected channel title + read-only advanced channel ID.
7. Review keyword/reply lines + default reply + scan settings + consent.
8. Press **START**; minimize; press **STOP** when done.

If Google says sign-in failed, check package name, SHA-1 (debug vs release), package + SHA-1 registration, `GOOGLE_ANDROID_CLIENT_ID`, correct `appAuthRedirectScheme`, OAuth consent/test users, requested scope, network, and current Google requirements. Never paste tokens/secrets into logs/issues.

## 5. `appAuthRedirectScheme`

Android `flutter_appauth` requires a redirect scheme. Source uses `appAuthRedirectScheme`. When `GOOGLE_ANDROID_CLIENT_ID` is `PREFIX.apps.googleusercontent.com`, source derives:

```text
com.googleusercontent.apps.PREFIX
```

and Dart uses redirect URL:

```text
com.googleusercontent.apps.PREFIX:/oauth2redirect
```

No redirect URL needs to be added for an Android Google OAuth client; do not invent a web/client secret. Verify current Google + flutter_appauth docs for release builds. `--dart-define` alone does not necessarily populate Gradle. Supply `GOOGLE_ANDROID_CLIENT_ID` to Gradle as an environment variable or `-PGOOGLE_ANDROID_CLIENT_ID=PREFIX.apps.googleusercontent.com`, in addition to `--dart-define=GOOGLE_ANDROID_CLIENT_ID=PREFIX.apps.googleusercontent.com`. If injection cannot reach Gradle in your Flutter version, edit the local `def appAuthRedirectScheme` assignment in `android/app/build.gradle` to return `com.googleusercontent.apps.PREFIX`, while still supplying Dart `GOOGLE_ANDROID_CLIENT_ID`; verify `manifestPlaceholders`.

## 6. GitHub Actions build APK if Flutter SDK is unavailable locally

Workflow: `.github/workflows/build-apk.yml`. It runs `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --debug`, uploads artifact `youtube_comment_replier-debug-apk`, which contains output file `app-debug.apk`, **does not** build release without signing/policy review.

1. Push source to GitHub (never commit secrets).
2. Repository **Settings → Secrets and variables → Actions → Variables**. Add `GOOGLE_ANDROID_CLIENT_ID`. Android OAuth client ID is not secret, but storing it as a repository secret also works if you adjust workflow reference; never print it in logs.
3. Register **this workflow build's SHA-1**. CI debug builds may generate an ephemeral debug keystore; local debug SHA-1 will not match CI. Print only SHA-1, never keystore contents/passwords. CI-generated SHA-1 must be registered in Google Cloud. Alternatively restore/create test-only debug keystore + matching registered SHA-1; do not expose keystore contents/passwords in logs; prefer registering CI SHA-1 for debug testing. `appAuthRedirectScheme` is derived after `GOOGLE_ANDROID_CLIENT_ID` reaches Gradle.
4. Run **Actions → Build Android debug APK → Run workflow**.
5. Download artifact `youtube_comment_replier-debug-apk`. Artifact exists only if workflow actually ran successfully. No artifact is claimed here.
6. Register SHA-1 for the phone-install build; if using Play App Signing for release, register Play-provided SHA-1 too.
7. If `GOOGLE_ANDROID_CLIENT_ID` is blank, source-only build can run, but Google OAuth will not work.

### GitHub Actions commands run by workflow

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug --dart-define=GOOGLE_ANDROID_CLIENT_ID=...
```

## 7. Release APK (only with real signing config; otherwise debug only)

Do not ship unverified private build to public users. Release requires:

- release keystore stored securely outside repo or injected securely in CI;
- `android/key.properties` locally (gitignored) or CI secrets, **no committed secrets**;
- `storeFile`, `storePassword`, `keyPassword`, `keyAlias`;
- `signingConfigs.release` + `buildTypes.release.signingConfig = signingConfigs.release` (source intentionally does not fake this);
- registered release SHA-1 + package + Android OAuth client;
- `GOOGLE_ANDROID_CLIENT_ID` for release-signed app;
- current YouTube Terms, API policy, commenting restrictions, verification, quota checks;
- Google OAuth verification requirements;
- Play Console / Play policies if distributing publicly;
- appropriate user consent + rate limits;
- testing on supported Android versions + verifying no duplicates/spam/rejected comments/quota runaway.

```powershell
flutter build apk --release `
  --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

Only report release APK if actually built + signed. Source handoff reports debug only; no release build attempted because no signing config.

## 8. Background operation + battery optimization

- Persistent notification on Android 13+ requires `POST_NOTIFICATIONS`; denial does not create a strict scanning guarantee.
- Foreground Service type `dataSync`; Android 14+ requires `FOREGROUND_SERVICE_DATA_SYNC`.
- Optional battery optimization exemption button requests Android exemption; user may deny. Check current Android restrictions, including `dataSync` time limits on newer Android versions, OEM app killers, Firebase/battery settings, etc.
- Phone must stay on + network + app not killed + not force-stopped + battery optimization must not stop it.
- App swipe-close/kill, phone off, network unavailable, OS/OEM kill, service timeout, insufficient permissions, quota, YouTube restrictions can stop scans. No strict 24/7.
- App restart restores saved settings + replied IDs + timing securely but does not auto-start; press START. Check `comments.list` + `replied_comment_ids` before replying to avoid duplicate.

## 9. Secret hygiene

Never commit/paste/print access token, refresh token, OAuth client secret, API key, private key, keystore, key.properties, keystore passwords, or token value. Android OAuth `GOOGLE_ANDROID_CLIENT_ID` + package + SHA-1 are identifiers, not secret key material. OAuth tokens use secure storage, never plain shared prefs or logs. `.gitignore` excludes keystore/key files + local env + generated google config.
