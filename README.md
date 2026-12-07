# youtube_comment_replier

Standalone **Android-only Flutter** app for replying to comments on **your own YouTube channel**. No laptop/server/cloud backend is required at runtime. No user-entered API key. No client secret inside the APK.

> **Verification status: NOT TESTED.** Flutter SDK, Dart, Java, Android SDK, Android device/emulator, Google OAuth client, YouTube quota, and signing were unavailable in the environment used to prepare this source. No APK was produced. See `docs/NOT_TESTED.md`. Tests are included but have not been run.

## Package and project

- Flutter project name: `youtube_comment_replier`
- Android application ID / package name: `com.example.youtubecommentreplier`
- Folder: `E:\OPEN CODE\youtube_comment_bot_android`
- Required Google scope only: `https://www.googleapis.com/auth/youtube.force-ssl`
- YouTube API: **YouTube Data API v3**
- OAuth: **Google OAuth 2.0 Android client**, registered with package name + APK SHA-1. A build-time `GOOGLE_ANDROID_CLIENT_ID` value must be supplied; this is not an API key or client secret.

## Simple flow

1. Open app.
2. **Sign in with Google.**
3. Grant only the requested YouTube permission.
4. App auto-detects **my YouTube Channel ID + title** using `channels.list(part=contentDetails,snippet,mine=true)`. Channel ID is read-only/advanced; nothing for the app user to type.
5. Review **`keyword|reply`** lines (case-insensitive substring; first matching keyword wins), **`default_reply`**, and scan settings. `default_reply` initially is `Thanks for watching!`.
6. Press **START** after consent checks.
7. **Minimize app.**
8. Press **STOP when done.**

## Matching and rate limits

- Scan interval: **60 seconds.**
- Random pause between replies: **180-240 seconds**, randomized per reply.
- If a keyword matches a top-level comment, send that keyword's reply. Otherwise send `default_reply`.
- `max_videos_to_check=0` means **all** uploads; `max_videos_to_check>0` checks only that many recent uploads.
- `max_comments_per_video=0` means **all** top-level comments; `max_comments_per_video>0` checks only that many comments per selected video.
- Skips comments authored by my channel, comments inserted by this app, already-replied comments, duplicates, comments with an existing own-channel reply, comments that cannot be replied to, and videos with comments disabled.
- Uses `commentThreads.list(part=snippet,videoId=...,maxResults=...,order=time)`, `comments.list(parentId=...)`, `comments.insert(part=snippet, snippet.parentId + snippet.textOriginal)`, uploads playlist pagination, `pageToken`, `nextPageToken`.
- Persists `last_reply_time`, `replied_comment_ids`, `keywords`, `default_reply`, `max_videos_to_check`, `max_comments_per_video`, `next_reply_time`, `bot_comment_ids`, `scan_interval`, and OAuth token material in **Android secure storage / Keystore-backed storage**, never plain shared preferences or logs. `scan_interval` is fixed at 60 seconds, not a user-adjustable scan setting.
- Handles offline/network loss, token refresh, expired permissions, comments disabled, quota, rate limit, invalid/rejected comments, general API errors, app restart, and Android background restrictions. Network scans resume safely when connected; permission/auth errors require sign-in or permission recovery. Unprocessed pending comments are rediscovered on a later scan; successfully replied comments are checked against persisted IDs and YouTube replies to avoid duplicates. App restart does **not** auto-start; press START again.

## Android Foreground Service

- Native Kotlin `YouTubeScanForegroundService`.
- Starts on START; stops on STOP.
- Persistent notification while running.
- Keeps process scanning while app is **minimized**, assuming Android permits it.
- Android 13+ requests `POST_NOTIFICATIONS`.
- Manifest includes `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC`, `foregroundServiceType="dataSync"`, and `INTERNET`.
- On Android 14+, `FOREGROUND_SERVICE_DATA_SYNC` applies. Android version-specific restrictions may apply; check current Android docs.
- Optional **battery optimization exemption** button uses Android `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`; not required and not a guarantee.
- **No strict 24/7 reliability.** Phone must stay on + network + app not killed + not force-stopped + battery optimization must not stop it + Android restrictions must not block it.
- App swipe-close/kill, process kill, force-stop, phone off, network unavailable, battery optimization, or Android background limits may stop scanning. No 24/7 promise. App cannot scan while network unavailable.

## Security

- No API key, OAuth client secret, access token, refresh token, private key, keystore, `.env`, or generated secret in source.
- Build-time `GOOGLE_ANDROID_CLIENT_ID` is an OAuth client identifier, not a secret API key.
- OAuth access/refresh token material returned by the provider is stored only through secure storage; it is not printed, not placed in shared preferences, not put in logs, not committed. No tokens are sent to any server except Google/YouTube APIs required for OAuth/API access. No extra backend.
- Sensitive error output is redacted. No token value is included in this source.
- Android backup disabled; cleartext traffic disabled.
- Sign out clears stored OAuth token. Revoke access in Google Account if needed.

## Build / test

```powershell
flutter pub get
flutter analyze
flutter test
$env:GOOGLE_ANDROID_CLIENT_ID = 'PREFIX.apps.googleusercontent.com'
flutter build apk --debug --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

Debug APK path when actually built: `build/app/outputs/flutter-apk/app-debug.apk`.

Release **only** after real signing configuration, matching registered SHA-1, current policy review, OAuth verification, and testing:

```powershell
flutter build apk --release --dart-define=GOOGLE_ANDROID_CLIENT_ID=$env:GOOGLE_ANDROID_CLIENT_ID
```

No release signing config is invented. Without real keystore credentials, report debug only. **No APK was produced for this source handoff.**

See `docs/SETUP.md`, `docs/USER_GUIDE.md`, `docs/POLICY_CHECKLIST.md`, `.github/workflows/build-apk.yml`, and `docs/NOT_TESTED.md`.

## Legal / policy caveats

Not legal advice. Automated commenting / mass keyword replies may violate YouTube Terms, API policy, community guidelines, spam rules, verification, quota, account standing, or other restrictions. Check **current** YouTube Terms, API Services Terms, Developer Policies, commenting restrictions, verification, quota, and Play policies. Require appropriate user consent and rate limits. Do not post irrelevant comments, spam, duplicate replies, impersonation, hidden automation, or bypass restrictions. No no-ban guarantee. Do not ship an unverified private build to public users.
