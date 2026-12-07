# User guide — extremely simple flow

## What this app does

On your own YouTube channel, it checks recent (or all selected) uploads for top-level comments. For an unreplied, eligible comment:

- if a configured `keyword` occurs anywhere in comment text, case-insensitive, send that keyword's `reply`;
- otherwise send `default_reply` (initially `Thanks for watching!`).

It runs every **60 seconds** while START is on and appropriate OS permissions permit. Between replies it waits a **random 180-240 seconds**. It does not require laptop/server/cloud. It does not ask for API key or client secret.

## Screen 1 — Sign in

1. Open **YouTube Comment Replier**.
2. Tap **Sign in with Google**.
3. Grant only requested YouTube permission.
4. If shown, confirm app build setup; this section is for the app builder, not an in-app key. No app user needs to paste API key, client secret, Channel ID, or OAuth token.

If Google cannot verify app, check current OAuth verification status. If permission was denied, sign in again and grant requested permission. If account has no YouTube channel, create/choose an eligible channel first. If network unavailable, retry when connected.

## Screen 2 — Review

### Channel

- Title shown.
- **Advanced** can show read-only Channel ID.
- Channel ID + title auto-detected; nothing to enter.

### Keyword replies

One per line:

```text
keyword|reply
```

Examples:

```text
price|You can find the current price in the video description.
PRICE|You can find the current price in the video description.
question|Thanks for asking! I will respond if I can.
thanks|Thanks for watching!
```

- Matching is case-insensitive substring, not phrase-only or regular expression.
- Keyword can contain spaces; it cannot contain `|`.
- Reply can contain `|`.
- Blank lines ignored.
- First matching keyword in list order wins.
- Leave list empty to send `default_reply` to eligible comments, or configure keyword replies.
- **Do not** configure irrelevant, spam, duplicate, impersonation, misleading, hidden-automation, policy-violating, or unpermitted replies.

### default_reply

- Edit reply used when no keyword matches.
- Cannot be empty.
- Initially `Thanks for watching!`.

### Scan settings

- `max_videos_to_check`: `0` = check **all** my uploads. `1`, `2`, ... check only that many. Cannot be negative.
- `max_comments_per_video`: `0` = check **all** top-level comments on each selected video. `1`, `2`, ... check only that many. Cannot be negative.
- Scan interval shown: `60` seconds; cannot scan if network unavailable; scan resumes safely when back.
- Rate limit shown: random `180-240` seconds between replies.
- Choose appropriate limits to avoid quota/spam. `0` can scan a large channel and consume YouTube API quota quickly; handle quota errors. Check current quota + policy.

### Consent check

Before START confirm:

- you own/control channel or are permitted to reply;
- replies are wanted, relevant, accurate, not spam, not impersonation, not hidden automation, not duplicate;
- you checked current YouTube Terms, API policy, commenting restrictions, verification, quota, rate limits, account restrictions;
- you will monitor activity and STOP if anything looks wrong.

## START

1. Tap **START**.
2. Android 13+ may ask **POST_NOTIFICATIONS**. Grant if you want persistent notification; denial does not equal scan reliability.
3. Optional **battery optimization exemption** can be requested. It is optional, not required, not a no-kill guarantee.
4. **Minimize app.**
5. Persistent notification says scanning while running.
6. Tap **STOP when done** in app (notification itself need not have stop).

## STOP

- Tap **STOP**.
- Cancels future scans + scheduled replies; does not delete replies already posted.
- Stops Foreground Service + persistent notification.
- Saved keywords/default/scan settings, last_reply_time, replied_comment_ids, bot IDs, secure OAuth token state persist according to app implementation; STOP does not clear posted comments.
- App restart does not auto-start; press START again after review.

## Skipped comments

App skips:

- comments already marked replied;
- duplicate scans / duplicate IDs;
- comments authored by my channel;
- comments inserted by this app;
- comments where an own-channel reply already exists, checked with `comments.list(parentId=...)`;
- comments that cannot be replied to;
- videos with comments disabled;
- comments not in selected video/comment limits, if limits are not `0`.

## Errors

- **Offline/network unavailable:** no scan possible; safe retry next scan; no scan if network unavailable; resumes safely when back. Do not assume pending comments were posted.
- **Token refresh:** app tries token refresh. If Google access token/refresh permission expired, revoked, or scope insufficient, sign in again + grant requested permission.
- **Expired permissions:** check Google Account connections + app sign-in; required scope only.
- **Comments disabled:** video is skipped; other videos continue. Commenting restrictions on your channel/comment/video can reject insert.
- **Quota / rate limit:** scan/reply stops or retries safely; check current YouTube quota + reduce `max_videos_to_check`, `max_comments_per_video`, keyword breadth, or wait; do not bypass.
- **Comment rejected / invalid / forbidden:** no reply marked sent unless YouTube reports success; check commenting restrictions + policy + appropriate relevance.
- **API error:** scan stops/retries or skips affected video safely; no secret/token value shown.
- **App restart:** saved secure state restored; app checks persisted `replied_comment_ids`, `last_reply_time`, next scheduled time, and YouTube own-channel replies to prevent duplicate; app not auto-started; user kill/battery/force-stop/network/phone-off may interrupt.
- **Background restriction:** keep phone on + network + app not killed + not force-stopped + battery optimization not stopping it. Swipe-close/kill/OS/OEM restriction/service timeout may stop it. No strict 24/7 reliability.

## Policy reminder

Not legal advice. No no-ban guarantee. Check current YouTube Terms, API Services Terms, Developer Policies, commenting restrictions, verification, quota, Play policies. Automated commenting / mass keyword replies may violate policy or spam rules. Stop + review if in doubt.
