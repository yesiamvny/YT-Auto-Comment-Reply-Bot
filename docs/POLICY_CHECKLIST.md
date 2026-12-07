# YouTube / API / distribution policy checklist

**Checklist only. Not legal advice. No full-compliance, no-ban, or policy-safety guarantee.** Laws and policies vary; check **current** official terms + verification requirements for your app, jurisdiction, account, audience, distribution, commercial use, and user consent.

## Official sources to check

- YouTube Terms of Service.
- YouTube API Services Terms.
- YouTube API Developer Policies.
- YouTube Data API v3 `channels`, `playlistItems`, `commentThreads`, `comments` documentation + error reasons + quota.
- YouTube commenting restrictions + community guidelines + spam policy + channel standing.
- Google OAuth 2.0 policies + sensitive/restricted scope verification requirements.
- `https://www.googleapis.com/auth/youtube.force-ssl` scope requirements + minimum necessary scope.
- Google Play Console / Play User Data / policy requirements if distributing publicly.
- Android privacy + Foreground Service + notification + battery optimization requirements for target SDK.

## Permission + secrets

- [ ] Request only `https://www.googleapis.com/auth/youtube.force-ssl`, only required YouTube permission.
- [ ] No API key. No client secret. No access token. No refresh token. No private key.
- [ ] No secrets in source, APK assets, resources, screenshots, logs, test output, issues, commits, chat, docs, CI output, backups, or crash reports.
- [ ] Android OAuth 2.0 client + package `com.example.youtubecommentreplier` + correct SHA-1 + correct signing key.
- [ ] Separate SHA-1 registration for debug/release/upload/Play app-signing as required.
- [ ] OAuth token material stored in Android Keystore-backed secure storage / secure storage, not plain shared preferences.
- [ ] `allowBackup=false`, no cleartext traffic, no unnecessary permissions.
- [ ] Sign-out + revocation + retention + deletion considered.
- [ ] Android 13+ `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC`, `foregroundServiceType=dataSync`.
- [ ] Optional battery optimization exemption is user-triggered + not required.

## Consent + user responsibility

- [ ] Obtain appropriate user consent before reading comments + posting replies.
- [ ] Confirm user owns/controls channel or is authorized.
- [ ] Confirm keyword/default replies are wanted, relevant, accurate, not misleading, not irrelevant.
- [ ] No spam, mass keyword spam, duplicate replies, fake engagement, artificial amplification, bot concealment, impersonation.
- [ ] No hiding automation or impersonating human authorship where not permitted.
- [ ] No bypassing YouTube restrictions, verification, quota, rate limits, moderation, commenting restrictions, account restrictions, or platform rules.
- [ ] No claims against YouTube policies; no replies violating community guidelines, privacy, copyright, defamation, harassment, commercial, legal, or platform restrictions.
- [ ] Stop when unsure; user reviews generated replies + monitors channel.

## Rate limits + reliability

- [ ] Scan interval 60 seconds.
- [ ] Random delay 180-240 seconds between replies.
- [ ] `max_videos_to_check=0` means all; `max_comments_per_video=0` means all; positive values cap; negatives rejected.
- [ ] Skip own-channel, bot, replied, duplicate, disabled, ineligible, already replied comments.
- [ ] Check `comments.list(parentId=...)` for existing own-channel replies.
- [ ] Handle `commentsDisabled`, quota, rateLimit, dailyLimit, insufficientPermissions, expired permissions, offline, token refresh, commentRejected, invalidComment, API errors, app restart.
- [ ] `last_reply_time`, `replied_comment_ids`, keyword/default/scan persistence.
- [ ] No strict 24/7 reliability claim. Phone on + network + app not killed + not force-stopped + battery + Android restrictions.
- [ ] App swipe-close/kill/battery optimization/phone off/network unavailable/force-stop may stop; no scan while network unavailable; resume safely.

## Distribution

- [ ] Check current YouTube verification + Google OAuth verification for sensitive/restricted scopes.
- [ ] Do not ship unverified private build to public users.
- [ ] Complete Play policies + user data disclosures + privacy policy + terms + support + deletion + consent for public distribution.
- [ ] Complete Google Play app-signing + release SHA-1 + release keystore secrets + testing.
- [ ] Do not claim legal advice, no-ban, full policy compliance, strict reliability, verified distribution, or permission to automate beyond user rights.
- [ ] Build/test output only if actual commands run; APK path only if actually built; screenshots only if actually generated.
- [ ] `flutter analyze`, `flutter test`, `flutter build apk --debug`, `flutter build apk --release` statuses reported honestly; release only with real signing.
- [ ] Review generated source + no fake testing + no fabricated outputs.

## Policy verification status

This source handoff does **not** verify current legal/policy status, Google OAuth verification, YouTube quota, Play approval, account standing, or permission to post. Human review required. No legal advice.
