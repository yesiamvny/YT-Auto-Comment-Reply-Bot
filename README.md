# YouTube Comment Replier

A standalone Android application for replying to comments on your own YouTube channel.
No laptop or separate server is required at runtime: install the APK, sign in with Google, choose replies, and press **START**.

> **Project status:** Source project. Build output must be generated. See **Verification status** below; no tested public APK is claimed unless one has actually been produced and tested.

---

## Contents

- [What it does](#what-it-does)
- [Features](#features)
- [How to use](#how-to-use)
- [Google OAuth + YouTube API setup](#google-oauth--youtube-api-setup)
- [App settings](#app-settings)
- [Keyword matching](#keyword-matching)
- [Scanning + reply limits](#scanning--reply-limits)
- [Background + Android restrictions](#background--android-restrictions)
- [Convert source to APK](#convert-source-to-apk)
  - [Option A: Build APK with GitHub Actions — no local SDK](#option-a-build-apk-with-github-actions--no-local-sdk)
  - [Option B: Build APK on your computer](#option-b-build-apk-on-your-computer)
  - [Debug vs release APK](#debug-vs-release-apk)
- [Install APK on Android](#install-apk-on-android)
- [Run checks](#run-checks)
- [Project structure](#project-structure)
- [Updating the app](#updating-the-app)
- [Privacy + secrets](#privacy--secrets)
- [YouTube policy + quota](#youtube-policy--quota)
- [Troubleshooting](#troubleshooting)
- [Verification status](#verification-status)

---

## What it does

The app checks comments on videos on your YouTube channel and posts replies.

For each **new top-level comment**, it chooses:

1. A **matching keyword reply**, if any keyword in your `keyword|reply` list appears in the comment.
2. Otherwise, your **`default_reply`**.

Default reply:

```text
Thanks for watching!
```

Example keyword list:

```text
# Format: keyword|reply
thank|Thank you so much! 😊
sub|Thanks for subscribing! More videos coming soon! 🎉
question|Great question! Check the video details. 👍
helpful|Glad it helped! 💪
great|So glad you enjoyed it! 🚀
```

Matching is **case-insensitive substring matching**.
If several keywords match, the **first matching keyword in list order** is used.
Blank lines are ignored. Invalid keyword lines are rejected.
A keyword match sends the matching reply; no keyword match sends `default_reply`.
Comments already replied to, duplicate comments, app/bot comments, comments authored by your own channel, ineligible comments, and comments on videos/channels where commenting is unavailable are skipped where the app can verify that.

YouTube replies are created through **YouTube Data API v3 `comments.insert`**.
The app reads channel/video/comment data through `channels.list`, `playlistItems.list`, `commentThreads.list`, and `comments.list` where needed.
**No API key is required.** The app uses **OAuth 2.0** for your own YouTube channel.

---

## Features

- Standalone Android app; no separate backend or laptop runtime.
- **Sign in with Google** + grant only `https://www.googleapis.com/auth/youtube.force-ssl`.
- **Automatically detect** your YouTube Channel ID + channel title.
- Channel ID is read-only under **Advanced**; you don’t normally need to type it.
- Scan recent videos, or scan all videos when supported settings are set to `0`.
- Choose **how many videos** and **how many comments per video** to scan.
- Keyword replies + default reply editor.
- **Continuous scanning** while the app is running.
- **START / STOP** controls.
- **Randomized reply spacing** between replies.
- **Duplicate prevention**, including checks for an existing own-channel reply.
- **Foreground Service + persistent notification** for scanning while the app is minimized when Android permits.
- Optional user-triggered **battery optimization exemption**.
- Scan status, recent errors, last scan, last reply, session reply counts, queued work.
- Secure token + settings persistence using Android Keystore-backed encrypted storage.
- Token refresh, session restoration, expired/revoked permission handling, network/offline recovery.
- Sensitive error output is redacted; secrets are not printed or logged.
- Simple **policy checklist**.
- No analytics or telemetry in the app.

---

## How to use

### For a user who already has an APK

1. Install the Android APK.
2. Open **YouTube Comment Replier**.
3. Tap **Sign in with Google**.
4. Choose the Google account that **owns the YouTube channel**.
5. Grant the requested YouTube permission.
6. Confirm your **channel title**; Channel ID appears under **Advanced**.
7. Review your keyword replies and `default_reply`.
8. Review scan settings.
9. Read + accept the required policy checklist.
10. Tap **START**.
11. You can **minimize** the app; scanning can continue while Android permits.
12. Tap **STOP** when finished.

### Important behavior

- First scan can check existing older + new comments not already replied to.
- Comments you already replied to are not replied to again when they can be verified.
- **Replies already sent are not recalled.**
- A reply in progress may complete even if you press **STOP**.
- **No automatic start after app restart, phone restart, app update, or OAuth renewal.**
- App settings + replied IDs + keywords + OAuth token persist if app is not uninstalled.
- Uninstalling the app or clearing app data removes local app data; it does **not** remove replies already posted on YouTube.
- Sign out removes local OAuth token; it does not revoke every external session independently unless supported. Check Google Account permissions if needed.

---

## Google OAuth + YouTube API setup

This is required before real use. It does not require a paid app subscription. Google project/API policy and verification rules still apply.

### Google Cloud project

1. Open **Google Cloud Console**.
2. Create or choose a project.
3. Enable **YouTube Data API v3**.
4. Configure **OAuth consent screen**:
   - app name;
   - support email;
   - privacy policy if required;
   - test users if the app is in testing;
   - current verification requirements for a public app.
5. Create **Credentials → OAuth client ID → Android**.
6. Register:
   - Package name: `com.example.youtubecommentreplier`
   - **SHA-1 certificate fingerprint** for the actual APK signing certificate.
7. Request only:

```text
https://www.googleapis.com/auth/youtube.force-ssl
```

**No Google API key. No OAuth client secret inside the app. No user-entered Channel ID or API key.**
The generated Google Android OAuth client provides a **client ID**, not an embedded client secret.
Do not confuse an OAuth **client ID** with a YouTube **API key** or OAuth **client secret**.

### OAuth client ID injected at build time

The app reads:

```text
GOOGLE_ANDROID_CLIENT_ID
```

Value shape:

```text
PREFIX.apps.googleusercontent.com
```

Example placeholder only:

```text
1234567890-example.apps.googleusercontent.com
```

`PREFIX` is the part before `.apps.googleusercontent.com`.
Gradle derives the matching OAuth redirect scheme:

```text
com.googleusercontent.apps.PREFIX
```

AppAuth receives this redirect URL:

```text
com.googleusercontent.apps.PREFIX:/oauth2redirect
```

Ensure package name, SHA-1, client ID, redirect scheme, and registered Google OAuth client all match.

### SHA-1 certificate fingerprint

**Debug build:**

```powershell
keytool -list -v `
  -keystore "$env:USERPROFILE\.android\debug.keystore" `
  -alias androiddebugkey `
  -storepass android `
  -keypass android
```

Copy the `SHA1:` value. `keytool` comes with JDK.
Register it with package `com.example.youtubecommentreplier`.

**Separate fingerprints may be required for:**

- local debug keystore;
- GitHub Actions debug keystore;
- release keystore;
- Play App Signing key, if applicable.

The GitHub Actions workflow prints the actual generated **CI debug certificate SHA-1**. Register that value for GitHub Actions debug builds, then re-run after `GOOGLE_ANDROID_CLIENT_ID` is configured.

---

## App settings

### Required user checks

- Signed in with the correct channel-owner Google account.
- Correct YouTube channel selected/detected.
- `https://www.googleapis.com/auth/youtube.force-ssl` granted.
- Keyword list + `default_reply` reviewed.
- Appropriate consent checkbox accepted.
- No production channel testing; use a test channel for first run.

### Scan settings

**Editable in app:**

```text
max_videos_to_check=0       # positive cap, or 0 = all uploads
max_comments_per_video=0    # positive cap, or 0 = all comments per selected video
```

- `max_videos_to_check`: positive number caps videos; `0` means all.
- `max_comments_per_video`: positive number caps comments; `0` means all.
- Negative values are rejected.
- Invalid numeric + keyword + `default_reply` input is rejected.

**Fixed current app timing:**

```text
scan_interval_seconds=60
min_reply_delay_seconds=180
max_reply_delay_seconds=240
```

- Scan interval: **60 seconds**, fixed in current app.
- Between replies: randomized **180-240 seconds**, fixed in current app.
- `scan_interval_seconds`, `min_reply_delay_seconds`, `max_reply_delay_seconds` are not user-editable app fields; they are serialized constants + documented runtime behavior.

**`max_videos_to_check=0`, `max_comments_per_video=0`, or frequent scans can increase mobile data, battery, YouTube API quota, and rate-limit pressure.** Small positive limits are safer. Scan interval is fixed at 60 seconds; press **STOP** when scanning isn’t needed.

---

## Keyword matching

File/editor format:

```text
keyword|reply
```

Rules:

```text
thank|Thank you!      → matches "thank", "Thanks", "THANK YOU", etc.
subscribe|...         → matches a comment containing "subscribe"
great|So glad!        → first matching keyword in list order wins
```

- Leading/trailing whitespace around keyword + reply is trimmed.
- Keyword matching is case-insensitive.
- Keyword is searched inside the comment, not only as a whole word.
- `keyword|reply` lines are separated by `|`; replies can contain `|` after the first separator.
- Blank lines + comment lines starting with `#` are ignored.
- Invalid lines are rejected in app editor; blank/invalid lines are not used for matching.
- `default_reply` is used only when no keyword matches.

---

## Scanning + reply limits

For each scan, the app can check uploads from your channel’s uploads playlist.
For videos checked, it reads **top-level comments**, not nested replies.
It checks comments already replied to before inserting a new reply.
It paces replies randomly **3–4 minutes** apart.
It can continue scanning while waiting to reply; already-replied IDs prevent duplicates.

**What limits output:**

- Per-app + per-video scan caps.
- Persisted `replied_comment_ids`.
- Checks for existing own-channel replies on YouTube.
- Randomized reply spacing.
- YouTube API quota + rate limits.
- Account restrictions.
- Comments disabled / rejected / invalid / ineligible.
- Network + authorization + service errors.
- Android background + battery + app-killing restrictions.

**The app does not recall comments/replies already sent.**
Review keyword replies before `START`; automated keyword replies can be irrelevant or repetitive if your rules are too broad.

---

## Background + Android restrictions

When `START` is pressed, the app starts a **Foreground Service**.
While running it shows a persistent notification; **STOP** stops it.

The app can scan while **minimized**, but Android decides what runs.
**No strict 24/7 guarantee.** Scanning can stop if:

- app is fully closed/swiped away or force-stopped;
- phone is off / restarting;
- app is killed by Android, memory pressure, OEM battery saver, or app cleaner;
- battery optimization / background restrictions are active;
- `POST_NOTIFICATIONS` permission is denied on Android 13+;
- network is unavailable or unstable;
- Foreground Service type restrictions, timeouts, or quota/API restrictions occur;
- OAuth token expires/revokes or permission is lost;
- device is in Doze / app standby.

To improve reliability:

1. Keep phone **on**.
2. Keep phone **connected to reliable internet**.
3. Keep app `START`ed; avoid force-stop / swipe-close.
4. Disable battery optimization for this app if you accept the implications.
5. Check manufacturer battery killer settings.
6. Keep screen on only if needed; screen-off behavior depends on Android + device.
7. Test minimized + screen-off + network reconnect on your phone.

**If reliable scanning whenever app is closed is required,** a separately hosted backend/worker is needed; this standalone phone app cannot override Android or Google restrictions.
**Do not promise 24/7 operation.**

---

# Convert source to APK

This repository contains an Android app. **APK = Android package file installed on an Android phone.**
There are two normal ways to build it.

## What “convert to APK” requires

- **Flutter SDK** (stable)
- **Dart SDK** (included with Flutter)
- **JDK 17**
- **Android SDK** + required Android SDK components
- Android Gradle build
- `GOOGLE_ANDROID_CLIENT_ID` at build time
- Package + SHA-1 registration in Google OAuth
- Internet for dependency downloads
- For release: real keystore + matching release SHA-1 + versioning + signing + verification + policy checks

**End users installing an APK need none of the build tools.**
**If you want to avoid downloading Flutter + JDK + Android SDK locally, use GitHub Actions.**

---

## Option A: Build APK with GitHub Actions — no local SDK

Repository includes:

```text
.github/workflows/build-apk.yml
```

It uses GitHub-hosted runners to:

```text
checkout source
→ restore Flutter Android scaffolding
→ set up Flutter
→ set up JDK 17
→ flutter pub get
→ flutter analyze --no-fatal-infos
→ flutter test
→ flutter build apk --debug
→ print actual generated debug certificate SHA-1
→ upload app-debug.apk artifact
```

### Steps

1. Push source to a GitHub repository.
2. Ensure `.github/workflows/build-apk.yml` is included.
3. **No secrets in source.**
4. Create Google Android OAuth client + package + SHA-1.
   First CI run can print CI debug SHA-1; register it, then re-run.
5. Add repository variable:

```text
Repo → Settings → Secrets and variables → Actions → Variables → New repository variable
```

```text
Name:  GOOGLE_ANDROID_CLIENT_ID
Value: PREFIX.apps.googleusercontent.com
```

This is an **OAuth client ID, not an API key or client secret.**

6. Run:

```text
Actions → Build Android debug APK → Run workflow
```

A push to `main` can also start it because workflow runs on push.
If it ran before `GOOGLE_ANDROID_CLIENT_ID` was added, re-run after adding it.

7. If `flutter analyze --no-fatal-infos`, `flutter test`, or build fails, open failed step and copy actual error output.
8. If successful, open **Artifacts**.
9. Download:

```text
youtube_comment_replier-debug-apk
```

10. Unzip; inside is `app-debug.apk`.

**GitHub Actions usage/minutes + artifact storage depend on repository type + current GitHub plan + account/organization limits.** Check current GitHub policy. Source can remain private or public; no app secrets are required in Git.
**GitHub Actions builds APK; it does not publish to Play Store, create a website download, or guarantee app runtime 24/7.**
**Debug APK from CI is for testing, not necessarily public production release.**

---

## Option B: Build APK on your computer

### Install build tools

- Flutter stable
- JDK 17
- Android SDK
- Android SDK platform tools + required components
- Git

Android Studio is optional; it can manage Android SDK, but command-line Flutter + JDK + Android SDK are enough.
Installing build tools requires disk space + download time + internet; avoid it if GitHub Actions route is sufficient.
**No Flutter/Java/Android SDK is needed on the phone receiving APK.**

### Build debug APK

Windows PowerShell:

```powershell
Set-Location "E:\OPEN CODE\youtube_comment_bot_android"

# If generated Android scaffolding is missing, restore it without overwriting existing source:
flutter create --platforms=android `
  --org com.example `
  --project-name youtube_comment_replier `
  --no-pub .

flutter pub get
flutter analyze --no-fatal-infos
flutter test

$env:GOOGLE_ANDROID_CLIENT_ID = 'PREFIX.apps.googleusercontent.com'

flutter build apk --debug `
  --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

**Important:** `--dart-define` passes value to Dart; Gradle also needs `GOOGLE_ANDROID_CLIENT_ID`.
This project reads **both**:

```text
Dart:    --dart-define=GOOGLE_ANDROID_CLIENT_ID=...
Gradle:  environment variable GOOGLE_ANDROID_CLIENT_ID
              or project property -PGOOGLE_ANDROID_CLIENT_ID=...
```

With PowerShell above, `$env:GOOGLE_ANDROID_CLIENT_ID` satisfies both for this build command.

**Output:**

```text
build/app/outputs/flutter-apk/app-debug.apk
```

### Build universal debug APK vs split APKs

```powershell
# One universal APK, simpler sharing/testing:
flutter build apk --debug `
  --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

```powershell
# Smaller per-ABI APKs; user needs correct CPU architecture version:
flutter build apk --debug --split-per-abi `
  --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

Universal APK is simpler; split APKs reduce per-file size but require correct distribution.
Actual output sizes must be measured on a real build; no size is claimed here.

---

## Debug vs release APK

### Debug APK

```powershell
flutter build apk --debug `
  --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

- For testing.
- Usually uses debug signing certificate.
- Register matching debug SHA-1 with Google OAuth.
- **Not recommended for public production release.**
- Android can install it if user allows unknown sources.

### Release APK

```powershell
flutter build apk --release `
  --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

- Needs **real release keystore**.
- Configure `android/key.properties` + signing config; **never commit keystore or passwords**.
- `versionCode` must increase for updates; `versionName` can change.
- Register matching **release SHA-1** with Google OAuth.
- Same package ID.
- Same signing key for all updates.
- **Output:** `build/app/outputs/flutter-apk/app-release.apk`.
- Public release needs current Google OAuth verification + YouTube policy + privacy + consent + testing + distribution checks.

### Release AAB for Google Play *(optional; no Play Store required)*

```powershell
flutter build appbundle --release `
  --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

AAB is commonly used for Play Store; **this project’s GitHub workflow builds debug APK, not Play Store release.**
Play Store is not required; own website / GitHub Releases direct APK is possible with signed release APK + verification.

---

## Install APK on Android

For debug APK / direct APK install:

1. Download `app-debug.apk` or `app-release.apk`.
2. Confirm file is complete + from trusted source.
3. On Android, open file.
4. When prompted, allow the **app/source that opened it** to **Install unknown apps**.
5. Install.
6. Return to app + Sign in.
7. Grant requested permissions.
8. Test on a **test YouTube channel first**.

**No Android SDK on phone.**
**No terminal / Flutter / GitHub required for a user who only receives APK.**
No Play Store account required for direct APK distribution; verify source + signature.
Do not disable security protections broadly; allow installs only for trusted source.
Distribute signed release, not debug, for public use.
Current app distribution must comply with current Android + Google + YouTube policies.

---

## Run checks

```powershell
Set-Location "E:\OPEN CODE\youtube_comment_bot_android"
flutter pub get
flutter analyze --no-fatal-infos
flutter test
```

Build:

```powershell
flutter build apk --debug `
  --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

### Real-world test checklist

- OAuth login + correct test channel.
- Permission grant + token restoration + refresh + revoked permission.
- Channel ID + title auto-detect.
- Keyword matching + default + invalid lines.
- Actual comment → exactly one correct reply.
- No duplicate reply after restart/rescan.
- Existing own-channel reply detection.
- Own-channel + bot + disabled + ineligible skip.
- Rate spacing + STOP + in-flight behavior.
- Minimize + screen-off + network offline/online + app restart.
- Foreground notification + STOP action.
- Battery optimization + Android version + OEM killers.
- YouTube API errors + quota + permissions + comment rejection.
- Update installation + versionCode + same keystore + SHA-1 + OAuth.
- Current YouTube + Google + Android policy checks.

---

## Project structure

```text
android/                         Android host + permissions + Foreground Service
android/app/                     Android app package + Gradle build
lib/                             Flutter UI + models + services
lib/screens/                     Sign in + review + policy screens
lib/models/                      Keyword rules + scan settings + YouTube models
lib/services/                    OAuth + YouTube API + scan + persistence + secure redaction
test/                            Unit + widget + mock tests
docs/                            Setup + user + policy + verification docs
.github/workflows/build-apk.yml  Free CI APK build workflow
pubspec.yaml                     Flutter package + dependencies + version
```

### Build metadata

```yaml
name: youtube_comment_replier
version: 1.0.0+1
```

Package ID:

```text
com.example.youtubecommentreplier
```

For your own public release, rename package ID consistently + register matching OAuth SHA-1 + package, then verify.
If changing package ID, check Android `namespace`, `applicationId`, Kotlin paths, OAuth package registration, and any external references.
Do not commit generated build output, local credentials, `.env`, keystore, `key.properties`, `client_secret`, `token`, or OAuth material.
`.gitignore` excludes common secret + generated outputs; inspect before `git add`.

---

## Updating the app

### Version

Increase version for each update:

```yaml
version: 1.0.0+1
```

→

```yaml
version: 1.0.1+2
```

```text
1.0.1 = versionName
2     = versionCode; must increase
```

### Build + distribute

1. `git pull`.
2. Change source.
3. Run `flutter analyze --no-fatal-infos`, `flutter test`, `flutter build apk --release` or re-run CI debug workflow.
4. Bump `versionCode` + `versionName`.
5. Build signed update with **same keystore** + matching OAuth SHA-1 + `GOOGLE_ANDROID_CLIENT_ID`.
6. Upload new APK to trusted download location / create GitHub Release / update Play listing if used.
7. Release notes + testing.
8. Users install update or receive auto-update if a supported update mechanism is used. **No auto-updater is included.**

**Direct APK:** user must replace/update app manually or use separate update checker.
**GitHub Actions artifacts alone do not auto-publish updates.**
**Play Store auto-update applies only if published correctly to Play.**

### No update-channel promise

No in-app update checker, no Play Console, no signed release pipeline, no Play Store release, no F-Droid release, and no update server are included in this repository.
No analytics or telemetry currently reports which users installed/run/updated which version.

Optional update checking can query a `version.json`, show an update, link signed APK; Android verifies same signing key.
Optional analytics/telemetry requires explicit consent + privacy policy + data disclosure + secure minimal event design; **not currently implemented.**

---

## Privacy + secrets

### Secrets never committed

Do not commit:

```text
Google API key
OAuth client secret
OAuth access/refresh token
Android keystore
keystore passwords
key.properties
client_secret.json
token.json
.env
private keys
YouTube account password
real user data
```

`GOOGLE_ANDROID_CLIENT_ID` is injected at build time; Android OAuth client ID is not an API key/client secret, but keep repository secrets out anyway.
Release keystore + passwords belong in secure local storage or protected CI secrets, not source.

### What app stores

Per installed app:

```text
OAuth token material
keywords
default reply
scan settings
replied comment IDs
bot comment IDs
rate-limit timestamps
channel info needed by app
```

Data is stored using secure local encrypted storage; Android backup + cleartext traffic are disabled.
No secrets or comment content are printed/logged by app.
Errors are redacted.

### What is sent

Required OAuth + API requests are sent to **Google / YouTube API** for:

```text
channel reading
video/comment reading
existing-reply checking
reply posting
token refresh / OAuth
```

**No separate app backend receives your data.**
**No app analytics or telemetry are sent.**
YouTube + Google process data under their terms + privacy policy.
Automated scanning reads comments on your channel; choose scopes/consent accordingly.

### Public source repo

Public source does not need embedded secrets.
Public APK must not contain secrets.
Do not publish a debug keystore or release keystore.
If a secret was accidentally committed, remove it, rotate/revoke it; git history still needs remediation.

---

## YouTube policy + quota

### Check current policy before running

Review current:

- YouTube Terms of Service
- YouTube API Services Terms + Developer Policies
- YouTube commenting + spam + community rules
- automated commenting restrictions
- Google OAuth verification + scope verification
- appropriate user consent
- API quota + rate limits + extension rules
- Android + Google Play policy if publishing through Play

### Automated replies can be risky

Automated commenting / mass keyword replies can violate YouTube policy, spam rules, rate limits, or channel community standards.
Keyword auto-replies can be considered spam, irrelevant, duplicate, misleading, impersonation, hidden automation, or bypassing restrictions unless appropriate + allowed.
Use only on channels you own/control; don’t impersonate; don’t post irrelevant/duplicate/misleading comments; don’t hide automation; don’t bypass restrictions; don’t auto-reply inappropriately.
Rate limiting reduces risk; **no no-ban guarantee.**

### Free does not mean unlimited

No paid app subscription is included. Source + CI can use free tools/tiers.
But Google Cloud project quota, OAuth verification, Google Workspace/Cloud conditions, GitHub Actions limits, Android distribution requirements, or policy assessment can have restrictions/costs.
**Check current official limits.**

**YouTube API quota** is typically per Google Cloud project; app users’ requests can share app project quota.
Reads + scans + `comments.insert` consume quota.
Shared app public distribution requires quota planning + verification + fair-use + appropriate scaling.
No claim of unlimited free operation.

---

## Troubleshooting

### `GOOGLE_ANDROID_CLIENT_ID is not configured`

Build variable missing. Re-run after setting repo variable or local `GOOGLE_ANDROID_CLIENT_ID`.
Flutter `--dart-define` alone may not satisfy Gradle-visible `appAuthRedirectScheme`; set environment/property too.
Register matching `appAuthRedirectScheme`, package + SHA-1 in Google OAuth.

### `appAuthRedirectScheme` mismatch

Check generated scheme:

```text
com.googleusercontent.apps.PREFIX
```

Registered redirect URL:

```text
com.googleusercontent.apps.PREFIX:/oauth2redirect
```

Check `PREFIX.apps.googleusercontent.com`, package `com.example.youtubecommentreplier`, matching SHA-1, no extra spaces.

### `Flutter create` scaffolding restore

If generated Flutter/Android files are missing:

```powershell
flutter create --platforms=android `
  --org com.example `
  --project-name youtube_comment_replier `
  --no-pub .
```

Then re-check custom Android files, manifest, Gradle, Foreground Service, OAuth scheme + package are intact.

### `flutter pub get` / package downloads

Check internet, Flutter stable, Dart version `^3.5.0`, `pubspec.yaml`, proxy/firewall.
Run `flutter clean`, then `flutter pub get`, `flutter analyze --no-fatal-infos`, `flutter test`.

### `java`, `keytool`, `sdkmanager`, Gradle errors

Install/configure JDK 17 + Android SDK + Android SDK components + `JAVA_HOME` + `ANDROID_HOME` / `ANDROID_SDK_ROOT`.
GitHub Actions route avoids local JDK + Android SDK.

### Build APK output not found

Check actual `flutter build apk` output + failed `flutter analyze --no-fatal-infos` / `flutter test`.
Output `build/app/outputs/flutter-apk/app-debug.apk` only if build succeeded.
CI artifact only if workflow succeeded + artifact uploaded.

### APK won’t install

Check correct Android ABI if `--split-per-abi`, unknown sources for trusted source, package/signature conflict, sufficient storage, Android version, complete download.
If replacing existing app with different keystore or package, uninstall first only if local app data loss acceptable; update same key required.

### Channel not found / no videos / no comments

Check signed-in account owns channel; correct `UC...` Channel ID; YouTube Data API enabled; `mine=true`; OAuth scope; uploads playlist; video comments enabled; comments not already replied; caps; scan interval; API quota; rate limits.

### `commentsDisabled`, `commentRejected`, `invalidComment`, `invalidCommentThread`, `invalidCommentParentId`

Check comment thread exists + not disabled + appropriate permissions + non-empty text + policy compliance + duplicate + keyword output not empty + ineligible target.

### `quotaExceeded`, `rateLimitExceeded`, `dailyLimitExceeded`, `userRateLimitExceeded`, `forbidden`, `insufficientPermissions`

Check current Google quota + project + scope + channel permissions + OAuth verification + rate spacing + scan limits. Don’t repeatedly retry in tight loops.

### `invalid_grant`, expired/revoked OAuth, token refresh failure

Sign out + sign in + grant `youtube.force-ssl` again; verify test user/verification + account + secure token; check system clock + network.

### Background scanning stopped

Check Foreground Service notification + STOP state + app not killed/force-stopped/swiped + phone on + network + battery optimization + manufacturer killer + Android Foreground Service timeout + internet + OAuth + quota. Restart `START`; app doesn’t auto-start.

### No analytics / no one listed

No app telemetry. Use Play Console only if publishing to Play; add explicitly consented telemetry separately if needed.

---

## Verification status

This README documents source behavior; **it is not proof of production readiness.**
See `docs/NOT_TESTED.md` for recorded verification + remaining checks.

Until actual outputs replace it:

```text
flutter pub get       NOT TESTED unless run
flutter analyze --no-fatal-infos       NOT TESTED unless run
flutter test          NOT TESTED unless run
flutter build apk     NOT TESTED unless run
real APK              NOT PRODUCED unless verified
Google OAuth + YouTube real testing
                      NOT TESTED
phone Foreground Service + 24/7
                      NOT TESTED / no guarantee
release + policy verification
                      NOT COMPLETE
```

No fake screenshots, no fake test output, no fake APK path, no legal advice, no no-ban guarantee, no production claim.

---

## Support + contributions

- Report reproducible issues with app version, Android version, device, clear steps, actual safe logs.
- **Do not paste OAuth tokens, API keys, secrets, private keys, real user comments, or sensitive channel data.**
- Review current policy + tests before changes.
- Keep rate limits + duplicate protection + permission minimization + secure token handling intact.
