# Serpantinum presets worker

Cloudflare Worker behind `https://api.serpantinum.dev`, also reachable at `https://serpantinum-presets.ilyamiro-work.workers.dev` for shells released before the move. It stores metadata, sessions, likes and counters in D1 and writes preset files to the GitHub repo `ilyamiro/serpantinum-presets`. No bulk bytes are served by Cloudflare: preview, `preset.json` and wallpaper are fetched straight from GitHub.

## Local development

Requirements: Node 20+, `curl`, `jq`, `python3`, ImageMagick (for the e2e script).

```sh
npm install
npm test                  # unit tests (vitest)
npm run typecheck
npm run e2e               # full local end-to-end run, see below
```

Run the API by hand:

```sh
npm run migrate:local     # create the local D1 schema (stored in .wrangler/)
npm run dev               # http://localhost:8787, ENVIRONMENT=dev, local D1 + KV
curl "http://localhost:8787/v1/auth/dev-login?login=alice"   # {"session": "<token>", "login": "alice"}
```

In `dev`:
- `LocalStorage` keeps files in the `DEV_FILES` KV namespace and serves them at `/dev-files/...` (same URL shapes as GitHub, rooted at the worker origin).
- `GET /v1/auth/dev-login?login=<name>[&return=<url>]` creates a fake user (account age 1 year) and a session. It returns 404 outside dev. The login `admin` is an admin (`ADMIN_LOGINS=admin` in `env.dev`).
- `wrangler dev --test-scheduled` exposes `GET /cdn-cgi/handler/scheduled` to run the hourly cron.
- Nothing contacts GitHub or Cloudflare, except that an upload naming plugins or a plugin download reads `PLUGIN_REGISTRY` (the e2e script serves its own). The dev script passes throwaway `SESSION_SECRET` and `IP_SALT` with `--var`.

`scripts/e2e-local.sh` applies migrations to a temporary persist dir, starts `wrangler dev` on port 8787 (override with `PORT=`), generates JPEGs with ImageMagick, then exercises auth, upload validation, sanitizing, duplicates, quotas, list/filters, detail, downloads, likes, cron trending, reports, admin, bans, delete and `/dev-files`. It stops the server it started (by process group of the PID it launched) and removes its temp dir.

## Layout

```
wrangler.jsonc          bindings, cron, vars, env.dev
migrations/0001_init.sql
src/index.ts            router, CORS, scheduled entry
src/auth.ts             OAuth, dev-login, sessions, /v1/me
src/presets.ts          list (cache), suggestions, detail, download, like, report, delete, admin
src/comments.ts         comment list, post (cooldown and limits), delete
src/upload.ts           multipart validation and publish pipeline
src/safety.ts           sanitize / sanitizeWidgets (imports src/assets/community/allowlist.json), keepPlugins
src/plugins.ts          plugins of an upload, checked against the marketplace registry, and plugin downloads, bookmarks and trending
src/jpeg.ts             JPEG magic + SOF marker walk
src/palette.ts          palette validation and color filters
src/storage.ts          Storage interface, LocalStorage
src/github.ts           GitHubStorage (releases, asset upload, Git Data API commit with retry)
src/state.ts            HMAC-signed OAuth state
src/quota.ts, trending.ts, cron.ts, http.ts, errors.ts, util.ts, env.ts
test/                   unit tests (GitHub calls are mocked)
scripts/e2e-local.sh
```

## API summary

Base `/v1`, JSON, CORS for `ALLOWED_ORIGINS`. Auth: `Authorization: Bearer <session>`. Errors: `{ "error": "<code>", "message": "..." }` with codes `unauthorized, forbidden, banned, account_too_new, quota_live, quota_daily, duplicate, invalid_preset, invalid_image, invalid_font, too_large, not_found, rate_limited, github_failed, registry_failed`.

| Method and path | Auth | Notes |
|---|---|---|
| `GET /presets?sort=trending\|popular\|new&q=&tag=&color=&author=&liked=1&cursor=` | only with `liked=1` | `liked=1` lists the caller's liked presets, uncached. `color` is one of `red, orange, yellow, green, blue, purple, pink, monochrome`, the wallpaper picker groups, matched on `mauve` or `blue`. 24 per page; `cursor` is a row-value range on the sort index, so later pages cost the same as the first. `tag` and `color` filter through `preset_tags` and `preset_colors`, which triggers on `presets` keep in step with its `tags` and `colors` JSON. Cached 300 s under `list_version` (uploads, deletes, reports, hides) and `counts_version` (likes and comments), so new counts show at once. The edge cache (`caches.default`) only works on a custom domain: on `*.workers.dev` every request reaches D1. Returns `{ presets, next }` |
| `GET /fresh` | - | Up to 12 suggestions for the sidebar on the Trending tab: presets outside the first trending page with at least 2 downloads or a like from someone other than the author, that are under 14 days old or have recent activity. Ordered by `(rising + 1) / (downloads + 10)`, divided by `1 + age / 30 days`, where `rising` is the same daily activity weighted by 0.5^age, so 10 downloads from a few days ago count for less than 2 or 3 from today, so newer and smaller presets that are growing come first. Stored in `snapshots` under `list_version` and rebuilt at most hourly (`rising` only changes with the cron), so a request reads one row. Returns `{ presets }`; the site shuffles them |
| `GET /explore?n=&exclude=` | - | Up to `n` (default 8, max 12) new presets for the slots the site puts after every 2 to 5 cards, at random, on the Trending tab, marked New: under 7 days old, under 30 downloads, outside the first trending page, and shown fewer than 400 times (`presets.exposure`). Picked at random, weighted by the square of the views they have left, so the least shown come first; `exclude` takes ids the page already has. The pool is stored in `snapshots` under `list_version` and rebuilt at most every hour, and kept in the edge cache for 60 s. One request in 4 adds 4 to `exposure` of every pick, behind the per-IP `EXPLORE_LIMITER` (10 per 60 s), so counting costs about 2 rows written per page. Never cached; returns `{ presets }` |
| `GET /presets/:id?comments=1` | optional | Detail, plus `palette` and `hidden`. Without a token it is the same for everyone (`likedByMe` and `mine` false) and kept in the edge cache for 60 s; uploads, deletes, likes, comments, reports and hide or unhide evict it. `comments=1` adds `commentPage`, the first page of `/comments`, and is sent with `Cache-Control: no-cache`; the site opens a preset with that one request and takes the like state from `/me`. With a token the row is read fresh and `comments` is ignored: the site only does this when the anonymous request returns 404, so owners and admins can open hidden presets |
| `POST /presets/:id/download` | - | 204, deduped per salted IP (/64 for IPv6) per preset per UTC day |
| `GET /plugins` | - | `{ downloads: { "<plugin id>": count }, bookmarks: {…}, comments: {…}, trending: {…} }`, each keyed by plugin id. `trending` uses the formula of presets, with bookmarks in place of likes (a bookmark by the plugin's owner does not count), kept in `snapshots` for an hour. Browsers keep the answer for 60 s |
| `POST /plugins/:id/download` | - | 204, deduped like preset downloads, 404 unless `PLUGIN_REGISTRY` lists the plugin |
| `PUT` / `DELETE /plugins/:id/bookmark` | yes | `{ bookmarks }`. `PUT` is 404 unless `PLUGIN_REGISTRY` lists the plugin |
| `PUT` / `DELETE /presets/:id/like` | yes | `{ likes }` |
| `POST /presets/:id/report` `{reason}` | yes | 204, hidden at 3 distinct reports, 20 reports per user per day |
| `GET /presets/:id/comments?before=` | optional | Newest first, 20 per page, `{ comments: [{ id, body, created, author, replies }], next }`. `replies` holds every reply to that comment, oldest first. Comments by banned users are left out, together with the replies to them. Pages are kept in the edge cache for 5 min under `presets.comment_version`, which posting, deleting and banning bump. `presets.comments` holds the visible count (Summary `comments`), kept in step by the same writes and recounted for a banned user's presets, so a hit costs only the preset row read |
| `POST /presets/:id/comments` `{body, parent?}` | yes | 201 with the comment. 1 to 200 characters, whitespace collapsed to single spaces. One comment per 60 s (`comment_cooldown`), checked first by the `COMMENT_LIMITER` rate limit binding so bursts are rejected before any D1 query and then exactly in D1, 5 per preset and 50 per rolling 24 h per user (`comment_limit`), GitHub account at least 30 days old. `parent` is the id of the comment to reply to; a reply to a reply joins the same thread, and `comment_gone` means it was deleted. Replies have their own cooldown of 10 s (`REPLY_LIMITER`) and count only towards the 50 per 24 h |
| `DELETE /presets/:id/comments/:commentId` | comment author, preset author or admin | 204, also deletes the replies to it |
| `GET` / `POST /plugins/:id/comments`, `DELETE /plugins/:id/comments/:commentId` | as for presets | Same rules and shared limits as preset comments, stored in the same table with the plugin id as `preset_id` (plugin ids contain a dot, preset ids never do). The list adds `total` and is not cached. Posting needs the plugin to be listed in `PLUGIN_REGISTRY`; the owner of its repo can delete comments |
| `POST /presets` (multipart) | yes | `preset, name, description, tags, preview, wallpaper, wallpaperSha256`, for live wallpapers `video, videoSha256, overlay`, and for presets with a `lockscreen` layout up to two lockscreen previews `lockPreview0, lockPreview1` (same limits as `preview`, returned as `lockPreviewUrls`), and `font` when `settings.theme.fontFamily` is set. Returns 201 with Detail |
| `DELETE /presets/:id` | owner/admin | Removes release, tag, git files and rows |
| `GET /me` | yes | `{ login, avatar, isAdmin, banned, liked, bookmarks, quota }`. `liked` lists the ids of every preset the caller liked, `bookmarks` those of the plugins they bookmarked |
| `GET /auth/login?return=` | - | Redirect to GitHub (no scopes), HMAC-signed state, no cookies |
| `GET /auth/callback` | - | Creates a 30-day session (SHA-256 stored), redirects to `return#session=<token>` |
| `POST /auth/logout` | yes | |
| `GET /auth/dev-login?login=&return=` | - | dev only |
| `POST /admin/presets/:id/hide\|unhide`, `POST /admin/users/:login/ban\|unban` | admin | `ban` also hides and deletes the user's presets in batches of 6, returning `{ banned, deleted, remaining }`; repeat while `remaining > 0` |

Uploads are limited to: JPEG preview <= 600 KB and <= 1920x1200, font <= 10 MB (TrueType, OpenType or a collection, checked by header), JPEG wallpaper <= 10 MB and <= 3840x3840, `preset` <= 256 KB, video <= 50 MB (MP4, MOV, WebM or MKV, checked by header), transparent PNG overlay <= 1.5 MB and no larger than the preview. Video widget clips (`clip-0`..`clip-9`, referenced by `wClip` on `video` widgets) are <= 10 MB each (MP4, MOV, WebM or MKV, checked by header) and have their own quota of 100 MB per rolling 24 h (`quota_clip`, tracked in `uploads.clip_bytes`). Image and video presets have separate quotas per author: 100 live image presets and 10 image uploads per rolling 24 h; 25 live video presets, 2 video uploads and 100 MB of video per rolling 24 h (`quota_video`, tracked in `uploads.video_bytes`). `/me` reports `live`/`today`, `liveVideo`/`videosToday`/`videoToday`, `clipToday` and their `max*` limits. Uploads also require GitHub accounts at least 30 days old. The stored `preset.json` is always the re-sanitized version. When `preset` names `plugins` (`[{ id }]`), the marketplace registry at `PLUGIN_REGISTRY` decides which of them stay: the listed ones are stored with the name the registry gives them and returned as `plugins` in the detail, and bar modules, menu buttons and widgets of any other plugin are dropped.

Cron `0 * * * *`: recompute `trending` and `rising`, only changed rows are written. Each day's activity is its downloads plus 3 per like (likes by the preset's author do not count). The score is that activity weighted by 0.82^age over 21 days, times a growth factor: activity in the last 3 days against the rate of the 11 days before them (scaled to the part of today that has passed, plus a prior of 3), clamped to 0.75 to 2. A steady preset keeps its score, a fast riser gets up to twice its weight and a fading one loses at most a quarter on top of the decay, purge `download_seen` older than today, purge expired sessions, and trim old `downloads_daily`, `plugin_downloads_daily` and `uploads` rows.

## Deployment checklist

Nothing below has been run. Do it in this order.

1. **Data repo**: `ilyamiro/serpantinum-presets` must exist with at least one commit on `main` (a README is enough). Only the worker writes to it.
2. **D1**: `npx wrangler d1 create presets_db`, copy the printed `database_id` into `wrangler.jsonc` (`d1_databases[0].database_id`, top level, not `env.dev`).
3. **Migrations**: `npx wrangler d1 migrations apply presets_db --remote`.
4. **GitHub OAuth app** (Settings, Developer settings, OAuth Apps): homepage `https://serpantinum.dev`, callback URL `https://api.serpantinum.dev/v1/auth/callback`. No scopes are requested. Note the client id and generate a client secret.
5. **Fine-grained PAT** (Settings, Developer settings, Fine-grained tokens): resource owner `ilyamiro`, repository access only `ilyamiro/serpantinum-presets`, permission Contents: read and write (Metadata read is implicit). It expires, so put the expiry date in your calendar and rotate it before then with `npx wrangler secret put GITHUB_TOKEN`. When it expires every upload and delete fails with `github_failed`.
6. **Secrets** (`npx wrangler secret put <NAME>`):
   - `GITHUB_CLIENT_ID`, `GITHUB_CLIENT_SECRET` from step 4
   - `GITHUB_TOKEN` from step 5
   - `SESSION_SECRET`: `openssl rand -hex 32`
   - `IP_SALT`: `openssl rand -hex 32`
   - optional `TELEGRAM_TOKEN`, `TELEGRAM_CHAT_ID` for new-upload notifications
7. **Vars** in `wrangler.jsonc` are already set: `GITHUB_REPO=ilyamiro/serpantinum-presets`, `GITHUB_BRANCH=main`, `ADMIN_LOGINS=ilyamiro`, `ALLOWED_ORIGINS=https://serpantinum.dev` (dev adds `http://localhost:3000`), `ENVIRONMENT=production`. Do not set `ENVIRONMENT=dev` in production: it enables dev-login.
8. **Deploy**: `npx wrangler deploy`.
9. **Domain**: `routes` in `wrangler.jsonc` attaches the custom domain `api.serpantinum.dev` (the `serpantinum.dev` zone is on Cloudflare) and `workers_dev` keeps `serpantinum-presets.ilyamiro-work.workers.dev` up, because older shells still point `apiBase` in `CommunityPresets.qml` there. The edge cache only works on the custom domain. The zone's Browser Cache TTL is set to Respect Existing Headers, so browsers keep the worker's `max-age`.
10. **Smoke test**: `curl https://api.serpantinum.dev/v1/presets` returns `{"presets":[],"next":null}`; `https://api.serpantinum.dev/v1/auth/dev-login?login=x` returns 404; sign in through the site, upload a preset, check the release `p-<id>` and `presets/<id>/` in the data repo.

GitHub release asset digests (`sha256:...`) are compared with `wallpaperSha256` and `videoSha256` when GitHub returns them; the upload is rolled back on mismatch.

Fonts: the file a preset's `theme.fontFamily` names is stored as the release asset `font.ttf`, `font.otf` or `font.ttc`, and `preset.json` gets `font: { file, url, sha256 }`. It is ignored when the preset sets no font family. The shell installs it into `${XDG_STATE_HOME:-~/.local/state}/serpantinum/fonts` as `preset-<id>.<ext>`.

Live wallpapers: `wallpaper.jpg` is always a JPEG (a frame of the video for live presets), so shells without video support still install them as a still. The video is an extra release asset `video.<ext>` and `overlay.png` holds the bar, dock and widget layers the site draws over the playing video. Detail adds `videoUrl`, `videoSha256` and `overlayUrl` (null for image presets), Summary adds `video`. The stored `preset.json` gets `video: { file, url, sha256 }`. In dev mode values over 20 MB are split across KV keys because local KV caps a value at 25 MiB.

## Free tier estimates

Cloudflare Workers Free: 100,000 requests/day, 10 ms CPU per request, 50 subrequests per request. D1 Free: 5 M rows read/day, 100 k rows written/day, 5 GB.

- No image decoding, JPEG validation is a marker walk, SHA-256 of the wallpaper is done by GitHub. Base64 uses `Buffer` only for the 2 small git blobs.
- An upload makes about 9 GitHub subrequests and about 8 D1 queries, well under 50.
- A cached list hit costs one `meta` row read. `GET /tags` keeps its result in the `snapshots` table under `list_version`, so the tag scan only reruns after an upload, delete, report or hide. A miss reads at most 300 rows (3 chunks of 100). With 300 s caching, even 10,000 list views/day cost far less than 1 M rows.
- A download ping is 3 D1 queries and 2 writes at most once per IP per preset per day. 20,000 pings/day is about 40,000 row writes.
- A comment is about 3 row writes (row and 2 indexes) plus the preset's `comment_version`. A cached comment page is 2 row reads, a miss about 40.
- Likes, reports and uploads are single-digit writes each. The hourly cron reads the last 30 days of `downloads_daily` (a few thousand rows at most) and writes only changed presets.
- At roughly 5,000 daily active users the worker stays around 20,000 to 40,000 requests/day, below the 100,000 limit. If it ever gets close, the first lever is caching `GET /presets/:id` and raising the list TTL.
