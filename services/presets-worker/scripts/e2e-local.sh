#!/usr/bin/env bash
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PORT="${PORT:-8787}"
BASE="http://127.0.0.1:${PORT}"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/presets-e2e.XXXXXX")"
STATE="$WORK/state"
LOG="$WORK/wrangler.log"
IMG_CMD=""
for candidate in magick convert; do
  if command -v "$candidate" >/dev/null 2>&1; then IMG_CMD="$candidate"; break; fi
done

for tool in curl jq python3 sha256sum; do
  command -v "$tool" >/dev/null 2>&1 || { echo "missing required tool: $tool"; exit 2; }
done
[ -n "$IMG_CMD" ] || { echo "ImageMagick (magick or convert) is required"; exit 2; }

if (exec 3<>"/dev/tcp/127.0.0.1/${PORT}") 2>/dev/null; then
  echo "port ${PORT} is already in use"
  exit 2
fi

SERVER_PID=""
REGISTRY_PID=""
cleanup() {
  [ -n "$REGISTRY_PID" ] && kill "$REGISTRY_PID" 2>/dev/null
  if [ -n "$SERVER_PID" ] && kill -0 "$SERVER_PID" 2>/dev/null; then
    kill -TERM -- "-$SERVER_PID" 2>/dev/null || kill -TERM "$SERVER_PID" 2>/dev/null
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      kill -0 "$SERVER_PID" 2>/dev/null || break
      sleep 0.3
    done
    kill -KILL -- "-$SERVER_PID" 2>/dev/null || true
  fi
  rm -rf "$WORK"
}
trap cleanup EXIT

PASS=0
FAIL=0
ok() { PASS=$((PASS + 1)); echo "  ok   $1"; }
bad() { FAIL=$((FAIL + 1)); echo "  FAIL $1"; }
expect_eq() {
  if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 (expected '$3', got '$2')"; fi
}

cd "$ROOT"
export WRANGLER_SEND_METRICS=false

echo "applying local migrations"
npx wrangler d1 migrations apply presets_db --env dev --local --persist-to "$STATE" >"$WORK/migrate.log" 2>&1 \
  || { cat "$WORK/migrate.log"; exit 1; }

mkdir -p "$WORK/registry"
echo '{"plugins":[{"id":"a.cat","name":"Cat","repo":"Alice/cat"}],"revoked":[]}' >"$WORK/registry/registry.json"
python3 -m http.server "$((PORT + 1))" --bind 127.0.0.1 --directory "$WORK/registry" >/dev/null 2>&1 &
REGISTRY_PID=$!

echo "starting wrangler dev on port ${PORT}"
setsid npx wrangler dev --env dev --local --port "$PORT" --ip 127.0.0.1 --persist-to "$STATE" --test-scheduled \
  --var SESSION_SECRET:e2e-session-secret IP_SALT:e2e-ip-salt "PLUGIN_REGISTRY:http://127.0.0.1:$((PORT + 1))/registry.json" >"$LOG" 2>&1 &
SERVER_PID=$!

for _ in $(seq 1 120); do
  if curl -fs "$BASE/" >/dev/null 2>&1; then break; fi
  kill -0 "$SERVER_PID" 2>/dev/null || { echo "wrangler dev exited early"; cat "$LOG"; exit 1; }
  sleep 0.5
done
curl -fs "$BASE/" >/dev/null 2>&1 || { echo "wrangler dev did not become ready"; cat "$LOG"; exit 1; }

IMG="$WORK/img"
mkdir -p "$IMG"

make_images() {
  local seed="$1"
  local r g b
  r=$(printf '%02x' $(((seed * 47 + 30) % 200 + 20)))
  g=$(printf '%02x' $(((seed * 83 + 60) % 200 + 20)))
  b=$(printf '%02x' $(((seed * 29 + 140) % 200 + 20)))
  "$IMG_CMD" -size 1920x1080 "gradient:#${r}${g}${b}-#${b}${r}${g}" -quality 85 "$IMG/wall_${seed}.jpg"
  "$IMG_CMD" -size 1600x900 "gradient:#${g}${b}${r}-#${r}${r}${b}" -quality 60 "$IMG/preview_${seed}.jpg"
}

make_preset() {
  python3 - "$1" "$2" "${3:-10}" <<'PY'
import json, os, sys
seed = int(sys.argv[1])
keys = ["base","mantle","crust","surface0","surface1","surface2","overlay0","overlay1","overlay2","text","subtext0","subtext1","blue","sapphire","teal","green","yellow","peach","maroon","red","pink","mauve"]
palette = {k: "#%02x%02x%02x" % ((30 + i * 9 + seed * 40) % 256, (60 + i * 5 + seed * 70) % 256, (90 + i * 3 + seed * 100) % 256) for i, k in enumerate(keys)}
preset = {
  "format": 1,
  "kind": "serpantinum-preset",
  "name": "ignored",
  "shellVersion": "9.9.9",
  "palette": palette,
  "settings": {
    "bar": {"height": 52, "floating": True, "modules": [{"id": "clock", "beforeCommand": "touch /tmp/pwned"}]},
    "dock": {"size": 48, "editing": True},
    "launcher": {"terminalCommand": "xterm -e", "columns": 4},
    "notifications": {"soundFile": "/x.wav", "dnd": True, "position": "top"},
    "general": {"language": "en"},
    "idle": {"timeout": 5},
    "theme": {"radius": 12, "activePreset": "evil", **({"fontFamily": os.environ["FONT_FAMILY"]} if os.environ.get("FONT_FAMILY") else {})},
    "lockscreen": {"backgroundMode": "wallpaper", "password": "hunter2"}
  },
  "widgets": [{"type": "clock", "x": int(sys.argv[3])}, {"type": "image", "src": "/etc/passwd"}, {"type": "notes"}] + [{"type": "video", "wClip": "clip-%d" % i, "imagePath": "/x.mp4"} for i in range(int(os.environ.get("WITH_CLIP") or 0))],
  "snapshot": {"width": 1920, "height": 1080},
  "wallpaper": "wallpaper.jpg"
}
if os.environ.get("WITH_PLUGINS"):
    preset["plugins"] = [{"id": "a.cat", "name": "Not its name"}, {"id": "b.dog", "name": "Dog"}]
    preset["settings"]["bar"]["modules"] = {"left": ["left", "p:a.cat/whiskas", "p:b.dog/paw"]}
    preset["widgets"] += [{"type": "p:a.cat/bed", "x": 1}, {"type": "p:b.dog/bed", "x": 1}]
json.dump(preset, open(sys.argv[2], "w"))
PY
}

BODY="$WORK/body.json"

req() {
  local method="$1" path="$2" token="${3:-}"
  shift 3 || shift $#
  local args=(-s -o "$BODY" -w '%{http_code}' -X "$method" "$BASE$path")
  [ -n "$token" ] && args+=(-H "Authorization: Bearer $token")
  curl "${args[@]}" "$@"
}

login_as() {
  curl -s "$BASE/v1/auth/dev-login?login=$1" | jq -r .session
}

upload() {
  local token="$1" name="$2" wall_seed="$3" palette_seed="$4"
  [ -f "$IMG/wall_${wall_seed}.jpg" ] || make_images "$wall_seed"
  make_preset "$palette_seed" "$WORK/preset_${palette_seed}.json" "${WIDGET_X:-10}"
  local sha
  sha=$(sha256sum "$IMG/wall_${wall_seed}.jpg" | cut -d' ' -f1)
  local extra=("${@:5}")
  req POST /v1/presets "$token" \
    --form-string "name=$name" \
    --form-string "description=Description of $name" \
    --form-string "tags=dark,minimal" \
    --form-string "wallpaperSha256=$sha" \
    --form-string "preset=$(cat "$WORK/preset_${palette_seed}.json")" \
    -F "preview=@$IMG/preview_${wall_seed}.jpg;type=image/jpeg" \
    -F "wallpaper=@$IMG/wall_${wall_seed}.jpg;type=image/jpeg" \
    "${extra[@]}"
}

echo "auth"
expect_eq "unauthenticated /v1/me" "$(req GET /v1/me '')" 401
TOKEN_ALICE=$(login_as alice)
TOKEN_BOB=$(login_as bob)
TOKEN_CAROL=$(login_as carol)
TOKEN_DAVE=$(login_as dave)
TOKEN_ADMIN=$(login_as admin)
expect_eq "dev-login returns 64 hex session" "$(echo -n "$TOKEN_ALICE" | grep -cE '^[0-9a-f]{64}$')" 1
expect_eq "/v1/me" "$(req GET /v1/me "$TOKEN_ALICE")" 200
expect_eq "me.login" "$(jq -r .login "$BODY")" alice
expect_eq "me.quota limits" "$(jq -c '[.quota.maxLive, .quota.maxPerDay, .quota.maxLiveVideo, .quota.maxVideosPerDay, .quota.maxVideoPerDay]' "$BODY")" "[100,10,25,2,$((100 * 1024 * 1024))]"
expect_eq "me.isAdmin false" "$(jq -r .isAdmin "$BODY")" false
req GET /v1/me "$TOKEN_ADMIN" >/dev/null
expect_eq "admin isAdmin" "$(jq -r .isAdmin "$BODY")" true
expect_eq "login redirect rejects foreign return" "$(req GET '/v1/auth/login?return=https://evil.example/' '')" 403
expect_eq "dev-login redirect to allowed origin" "$(curl -s -o /dev/null -w '%{http_code}' "$BASE/v1/auth/dev-login?login=zed&return=http://localhost:3000/presets")" 302
expect_eq "dev-login rejects foreign return" "$(curl -s -o /dev/null -w '%{http_code}' "$BASE/v1/auth/dev-login?login=zed&return=https://evil.example/")" 403
expect_eq "CORS preflight allows origin" "$(curl -s -o /dev/null -D - -X OPTIONS -H 'Origin: http://localhost:3000' "$BASE/v1/presets" | grep -ci '^access-control-allow-origin: http://localhost:3000')" 1
expect_eq "CORS blocks unknown origin" "$(curl -s -o /dev/null -D - -H 'Origin: https://evil.example' "$BASE/v1/presets" | grep -ci '^access-control-allow-origin')" 0

echo "upload validation"
expect_eq "upload without session" "$(upload '' Nope 1 1)" 401
make_images 1
printf 'not a jpeg' >"$IMG/bad.jpg"
sha1=$(sha256sum "$IMG/wall_1.jpg" | cut -d' ' -f1)
make_preset 1 "$WORK/preset_1.json"
status=$(req POST /v1/presets "$TOKEN_ALICE" --form-string "name=Bad" --form-string "wallpaperSha256=$sha1" \
  --form-string "preset=$(cat "$WORK/preset_1.json")" -F "preview=@$IMG/bad.jpg;type=image/jpeg" -F "wallpaper=@$IMG/wall_1.jpg;type=image/jpeg")
expect_eq "non-jpeg preview rejected" "$status/$(jq -r .error "$BODY")" "422/invalid_image"
status=$(req POST /v1/presets "$TOKEN_ALICE" --form-string "name=" --form-string "wallpaperSha256=$sha1" \
  --form-string "preset=$(cat "$WORK/preset_1.json")" -F "preview=@$IMG/preview_1.jpg" -F "wallpaper=@$IMG/wall_1.jpg")
expect_eq "empty name rejected" "$status/$(jq -r .error "$BODY")" "422/invalid_preset"
status=$(req POST /v1/presets "$TOKEN_ALICE" --form-string "name=Wrong hash" \
  --form-string "wallpaperSha256=$(printf '0%.0s' $(seq 1 64))" \
  --form-string "preset=$(cat "$WORK/preset_1.json")" -F "preview=@$IMG/preview_1.jpg" -F "wallpaper=@$IMG/wall_1.jpg")
expect_eq "wallpaper hash mismatch rejected" "$status/$(jq -r .error "$BODY")" "422/invalid_image"
expect_eq "nothing was stored by failed uploads" "$(req GET '/v1/presets?sort=new' '')/$(jq '.presets | length' "$BODY")" "200/0"

echo "upload"
status=$(upload "$TOKEN_ALICE" "Alice one" 1 1)
expect_eq "alice upload 1" "$status" 201
ID1=$(jq -r .id "$BODY")
expect_eq "id format" "$(echo -n "$ID1" | grep -cE '^[a-z0-9]{10}$')" 1
expect_eq "detail author" "$(jq -r .author.login "$BODY")" alice
expect_eq "detail mine" "$(jq -r .mine "$BODY")" true
expect_eq "detail wallpaper size" "$(jq -r '"\(.wallpaperWidth)x\(.wallpaperHeight)"' "$BODY")" 1920x1080
expect_eq "accent has 5 colors" "$(jq '.accent | length' "$BODY")" 5
PREVIEW_URL=$(jq -r .previewUrl "$BODY")
WALLPAPER_URL=$(jq -r .wallpaperUrl "$BODY")
PRESET_URL=$(jq -r .presetUrl "$BODY")

echo "files via /dev-files"
expect_eq "preset.json url shape" "$PRESET_URL" "$BASE/dev-files/presets/$ID1/preset.json"
expect_eq "wallpaper url shape" "$WALLPAPER_URL" "$BASE/dev-files/releases/p-$ID1/wallpaper.jpg"
curl -s -o "$WORK/stored.json" -w '%{content_type}' "$PRESET_URL" >"$WORK/ct"
expect_eq "preset.json content type" "$(cat "$WORK/ct")" "application/json; charset=utf-8"
expect_eq "stored settings are sanitized" "$(jq -c .settings "$WORK/stored.json")" \
  '{"bar":{"height":52,"floating":true,"modules":[{"id":"clock"}]},"dock":{"size":48},"launcher":{"columns":4},"notifications":{"position":"top"},"theme":{"radius":12},"lockscreen":{"backgroundMode":"wallpaper"}}'
expect_eq "stored widgets are sanitized" "$(jq -c .widgets "$WORK/stored.json")" '[{"type":"clock","x":10},{"type":"notes"}]'
expect_eq "stored wallpaper metadata" "$(jq -c '.wallpaper | [.file, .sha256, .width, .height]' "$WORK/stored.json")" "[\"wallpaper.jpg\",\"$sha1\",1920,1080]"
expect_eq "stored author" "$(jq -r .author.login "$WORK/stored.json")" alice
expect_eq "snapshot is not stored" "$(jq 'has("snapshot")' "$WORK/stored.json")" false
curl -s -o "$WORK/wall.jpg" -w '%{content_type}' "$WALLPAPER_URL" >"$WORK/ct"
expect_eq "wallpaper content type" "$(cat "$WORK/ct")" image/jpeg
expect_eq "wallpaper bytes match" "$(sha256sum "$WORK/wall.jpg" | cut -d' ' -f1)" "$sha1"
curl -s -o "$WORK/prev.jpg" -w '%{content_type}' "$PREVIEW_URL" >"$WORK/ct"
expect_eq "preview content type" "$(cat "$WORK/ct")" image/jpeg
expect_eq "preview bytes match" "$(sha256sum "$WORK/prev.jpg" | cut -d' ' -f1)" "$(sha256sum "$IMG/preview_1.jpg" | cut -d' ' -f1)"
expect_eq "unknown dev file" "$(curl -s -o /dev/null -w '%{http_code}' "$BASE/dev-files/presets/nothing/preset.json")" 404

echo "duplicates"
status=$(upload "$TOKEN_BOB" "Bob copy" 1 4)
expect_eq "same wallpaper and widgets" "$status/$(jq -r .error "$BODY")" "409/duplicate"
status=$(upload "$TOKEN_ALICE" "Alice copy" 1 1)
expect_eq "same wallpaper and widgets by same author" "$status/$(jq -r .error "$BODY")" "409/duplicate"
status=$(WIDGET_X=14 upload "$TOKEN_BOB" "Bob same wallpaper only" 1 4)
expect_eq "same wallpaper with shifted widgets is allowed" "$status" 201
ID_BOB=$(jq -r .id "$BODY")

echo "quotas"
expect_eq "alice upload 2" "$(upload "$TOKEN_ALICE" "Alice two" 5 6)" 201
ID2=$(jq -r .id "$BODY")
expect_eq "alice upload 3" "$(upload "$TOKEN_ALICE" "Alice three" 7 8)" 201
ID3=$(jq -r .id "$BODY")
TOKEN_QUINN=$(login_as quinn)
QUINN_IDS=()
for i in $(seq 1 10); do
  upload "$TOKEN_QUINN" "Quinn $i" $((100 + i)) $((100 + i)) >/dev/null
  QUINN_IDS+=("$(jq -r .id "$BODY")")
done
status=$(upload "$TOKEN_QUINN" "Quinn eleven" 111 111)
expect_eq "daily quota" "$status/$(jq -r .error "$BODY")" "429/quota_daily"
for id in "${QUINN_IDS[@]}"; do req DELETE "/v1/presets/$id" "$TOKEN_QUINN" >/dev/null; done
req GET /v1/me "$TOKEN_QUINN" >/dev/null
expect_eq "deleting does not refund daily quota" "$(jq -c '[.quota.live, .quota.today]' "$BODY")" "[0,10]"
req GET /v1/me "$TOKEN_ALICE" >/dev/null
expect_eq "me quota after uploads" "$(jq -c '[.quota.live, .quota.today]' "$BODY")" "[3,3]"

echo "list"
expect_eq "list new" "$(req GET '/v1/presets?sort=new' '')" 200
expect_eq "list shows every preset of alice + bob" "$(jq '.presets | length' "$BODY")" 4
expect_eq "next is null" "$(jq -r '.next' "$BODY")" null
expect_eq "newest first" "$(jq -r '.presets[0].id' "$BODY")" "$ID3"
req GET '/v1/presets?sort=new&author=alice' '' >/dev/null
expect_eq "author filter" "$(jq '.presets | length' "$BODY")" 3
req GET '/v1/presets?q=bob' '' >/dev/null
expect_eq "search by name" "$(jq -r '.presets | map(.id) | join(",")' "$BODY")" "$ID_BOB"
req GET '/v1/presets?tag=dark' '' >/dev/null
expect_eq "tag filter" "$(jq '.presets | length' "$BODY")" 4
req GET '/v1/presets?tag=light' '' >/dev/null
expect_eq "tag filter no match" "$(jq '.presets | length' "$BODY")" 0
req GET '/v1/presets?author=alice' '' >/dev/null
alice_total=$(jq '.presets | length' "$BODY")
alice_colored=0
for color in red orange yellow green blue purple pink monochrome; do
  req GET "/v1/presets?author=alice&color=$color" '' >/dev/null
  alice_colored=$((alice_colored + $(jq '.presets | length' "$BODY")))
done
expect_eq "every preset has a color group" "$((alice_colored >= alice_total))" 1
req GET '/v1/presets?author=alice&color=magenta' '' >/dev/null
expect_eq "unknown color is ignored" "$(jq '.presets | length' "$BODY")" "$alice_total"
req GET '/v1/presets?sort=popular' '' >/dev/null
expect_eq "popular sort responds" "$(jq '.presets | length' "$BODY")" 4
headers=$(curl -s -D - -o /dev/null "$BASE/v1/presets?sort=new")
expect_eq "list is cacheable for 300 s" "$(echo "$headers" | grep -ci '^cache-control: public, max-age=300')" 1
expect_eq "top tags" "$(req GET /v1/tags '')/$(jq -c '[.tags[] | select(.tag == "dark" or .tag == "minimal") | .tag] | sort' "$BODY")" '200/["dark","minimal"]'
TAGS_FIRST=$(cat "$BODY")
req GET /v1/tags '' >/dev/null
expect_eq "top tags are stable across snapshot and cache" "$(cat "$BODY")" "$TAGS_FIRST"
summary_keys=$(req GET '/v1/presets?sort=new' '' >/dev/null; jq -r '.presets[0] | keys | join(",")' "$BODY")
expect_eq "summary shape" "$summary_keys" "accent,author,comments,created,description,downloads,id,likes,name,previewUrl,tags,video"

echo "detail"
expect_eq "detail anonymous" "$(req GET "/v1/presets/$ID1" '')" 200
expect_eq "likedByMe false" "$(jq -r '[.likedByMe, .mine] | @csv' "$BODY")" "false,false"
expect_eq "detail has palette" "$(jq '.palette | length' "$BODY")" 22
expect_eq "detail has presetUrl and shellVersion" "$(jq -r '[(.presetUrl | length > 0), .shellVersion] | @csv' "$BODY")" "true,\"9.9.9\""
expect_eq "detail missing id" "$(req GET /v1/presets/zzzzzzzzzz '')" 404

echo "downloads"
dl() { curl -s -o /dev/null -w '%{http_code}' -X POST -H "CF-Connecting-IP: $1" "$BASE/v1/presets/$ID_BOB/download"; }
expect_eq "download 1" "$(dl 203.0.113.5)" 204
expect_eq "download same ip deduped" "$(dl 203.0.113.5)" 204
expect_eq "download other ip" "$(dl 203.0.113.6)" 204
expect_eq "ipv6 download" "$(dl 2001:db8:1:2:aaaa::1)" 204
expect_eq "ipv6 same /64 deduped" "$(dl 2001:db8:1:2:bbbb::2)" 204
req GET "/v1/presets/$ID_BOB" '' >/dev/null
expect_eq "download counter" "$(jq .downloads "$BODY")" 3
expect_eq "download unknown preset" "$(curl -s -o /dev/null -w '%{http_code}' -X POST "$BASE/v1/presets/zzzzzzzzzz/download")" 404

echo "plugin downloads"
pdl() { curl -s -o /dev/null -w '%{http_code}' -X POST -H "CF-Connecting-IP: $2" "$BASE/v1/plugins/$1/download"; }
expect_eq "plugin download" "$(pdl a.cat 203.0.113.5)" 204
expect_eq "plugin download same ip deduped" "$(pdl a.cat 203.0.113.5)" 204
expect_eq "plugin download other ip" "$(pdl a.cat 203.0.113.6)" 204
expect_eq "unlisted plugin is not counted" "$(pdl b.dog 203.0.113.5)" 404
expect_eq "plugin counts" "$(req GET /v1/plugins '')/$(jq -c .downloads "$BODY")" '200/{"a.cat":2}'

echo "plugin bookmarks"
plugin_bookmark() { req "$1" "/v1/plugins/$2/bookmark" "$3"; }
expect_eq "bookmark needs auth" "$(plugin_bookmark PUT a.cat '')" 401
expect_eq "bookmark on unlisted plugin" "$(plugin_bookmark PUT b.dog "$TOKEN_BOB")" 404
expect_eq "bookmark" "$(plugin_bookmark PUT a.cat "$TOKEN_BOB")/$(jq .bookmarks "$BODY")" "200/1"
expect_eq "bookmark twice is idempotent" "$(plugin_bookmark PUT a.cat "$TOKEN_BOB")/$(jq .bookmarks "$BODY")" "200/1"
expect_eq "owner bookmarks own plugin" "$(plugin_bookmark PUT a.cat "$TOKEN_ALICE")/$(jq .bookmarks "$BODY")" "200/2"
expect_eq "bookmark counts" "$(req GET /v1/plugins '')/$(jq -c .bookmarks "$BODY")" '200/{"a.cat":2}'
expect_eq "own bookmark is marked" "$(npx wrangler d1 execute presets_db --env dev --local --persist-to "$STATE" --json --command "SELECT SUM(own) AS n FROM plugin_bookmarks" 2>/dev/null | jq '.[0].results[0].n')" 1
req GET /v1/me "$TOKEN_BOB" >/dev/null
expect_eq "bookmarks in /v1/me" "$(jq -c '[.bookmarks, .liked]' "$BODY")" '[["a.cat"],[]]'
expect_eq "remove bookmark" "$(plugin_bookmark DELETE a.cat "$TOKEN_BOB")/$(jq .bookmarks "$BODY")" "200/1"
expect_eq "remove bookmark twice is idempotent" "$(plugin_bookmark DELETE a.cat "$TOKEN_BOB")/$(jq .bookmarks "$BODY")" "200/1"
req GET /v1/me "$TOKEN_BOB" >/dev/null
expect_eq "removed bookmark leaves /v1/me" "$(jq -c .bookmarks "$BODY")" '[]'
expect_eq "plugin has a trending score" "$(req GET /v1/plugins '')/$(jq '.trending["a.cat"] > 0' "$BODY")" "200/true"

echo "likes"
expect_eq "like needs auth" "$(req PUT "/v1/presets/$ID1/like" '')" 401
expect_eq "like" "$(req PUT "/v1/presets/$ID1/like" "$TOKEN_BOB")/$(jq .likes "$BODY")" "200/1"
expect_eq "like twice is idempotent" "$(req PUT "/v1/presets/$ID1/like" "$TOKEN_BOB")/$(jq .likes "$BODY")" "200/1"
expect_eq "second user like" "$(req PUT "/v1/presets/$ID1/like" "$TOKEN_CAROL")/$(jq .likes "$BODY")" "200/2"
req GET "/v1/presets/$ID1" "$TOKEN_BOB" >/dev/null
expect_eq "likedByMe true" "$(jq .likedByMe "$BODY")" true
req GET /v1/me "$TOKEN_BOB" >/dev/null
expect_eq "liked ids in /v1/me" "$(jq -r '.liked | join(",")' "$BODY")" "$ID1"
req GET /v1/me "$TOKEN_ALICE" >/dev/null
expect_eq "liked ids are per user" "$(jq '.liked | length' "$BODY")" 0
expect_eq "liked filter needs auth" "$(req GET '/v1/presets?liked=1' '')" 401
expect_eq "liked filter" "$(req GET '/v1/presets?liked=1' "$TOKEN_BOB")/$(jq -r '[.presets[].id] | join(",")' "$BODY")" "200/$ID1"
expect_eq "liked filter is per user" "$(req GET '/v1/presets?liked=1' "$TOKEN_ALICE")/$(jq '.presets | length' "$BODY")" "200/0"
expect_eq "unlike" "$(req DELETE "/v1/presets/$ID1/like" "$TOKEN_BOB")/$(jq .likes "$BODY")" "200/1"
expect_eq "unlike twice is idempotent" "$(req DELETE "/v1/presets/$ID1/like" "$TOKEN_BOB")/$(jq .likes "$BODY")" "200/1"
req GET /v1/me "$TOKEN_BOB" >/dev/null
expect_eq "unlike leaves /v1/me liked" "$(jq '.liked | length' "$BODY")" 0

echo "comments"
comment() { req POST "/v1/presets/$1/comments" "$2" -H 'Content-Type: application/json' -d "$3"; }
expect_eq "comment needs auth" "$(comment "$ID1" '' '{"body":"cool"}')" 401
expect_eq "empty comment rejected" "$(comment "$ID1" "$TOKEN_BOB" '{"body":"   "}')/$(jq -r .error "$BODY")" "400/invalid_comment"
expect_eq "long comment rejected" "$(comment "$ID1" "$TOKEN_BOB" "{\"body\":\"$(printf 'a%.0s' $(seq 1 201))\"}")/$(jq -r .error "$BODY")" "400/invalid_comment"
expect_eq "bob comments" "$(comment "$ID1" "$TOKEN_BOB" '{"body":"  cool\n preset "}')/$(jq -r .body "$BODY")/$(jq -r .author.login "$BODY")" "201/cool preset/bob"
BOB_COMMENT=$(jq -r .id "$BODY")
expect_eq "cooldown blocks a second comment" "$(comment "$ID1" "$TOKEN_BOB" '{"body":"again"}')/$(jq -r .error "$BODY")" "429/comment_cooldown"
expect_eq "carol comments" "$(comment "$ID1" "$TOKEN_CAROL" '{"body":"nice"}')" 201
CAROL_COMMENT=$(jq -r .id "$BODY")
expect_eq "dave comments" "$(comment "$ID1" "$TOKEN_DAVE" '{"body":"love it"}')" 201
DAVE_COMMENT=$(jq -r .id "$BODY")
expect_eq "comment on unknown preset" "$(comment zzzzzzzzzz "$TOKEN_ALICE" '{"body":"hi"}')" 404
expect_eq "list comments newest first" "$(req GET "/v1/presets/$ID1/comments" '')/$(jq -r '[.comments[].body] | join(",")' "$BODY")/$(jq .next "$BODY")" "200/love it,nice,cool preset/null"
expect_eq "list comments before cursor" "$(req GET "/v1/presets/$ID1/comments?before=$CAROL_COMMENT" '')/$(jq -r '[.comments[].body] | join(",")' "$BODY")" "200/cool preset"
detail_comments() { req GET "/v1/presets/$1?comments=1" "${2:-}" >/dev/null; jq -r 'if has("commentPage") then ([.commentPage.comments[].body] | join(",")) + "/" + (.commentPage.next | tostring) else "none" end' "$BODY"; }
expect_eq "detail with comments" "$(detail_comments "$ID1")" "love it,nice,cool preset/null"
expect_eq "detail with comments keeps detail fields" "$(jq -r '[.id, .comments, .likedByMe, .mine] | @csv' "$BODY")" "\"$ID1\",3,false,false"
ccontrol=$(curl -s -o /dev/null -D - "$BASE/v1/presets/$ID1?comments=1" | tr -d '\r' | awk -F': ' 'tolower($1)=="cache-control"{print $2}')
expect_eq "detail with comments is not kept by browsers" "$ccontrol" "no-cache"
expect_eq "cached detail with comments" "$(detail_comments "$ID1")" "love it,nice,cool preset/null"
expect_eq "plain detail has no comment page" "$(req GET "/v1/presets/$ID1" '')/$(jq 'has("commentPage")' "$BODY")" "200/false"
expect_eq "signed-in detail ignores comments=1" "$(detail_comments "$ID1" "$TOKEN_ALICE")/$(jq .mine "$BODY")" "none/true"
expect_eq "detail with comments on unknown preset" "$(req GET "/v1/presets/zzzzzzzzzz?comments=1" '')" 404
expect_eq "alice replies to bob" "$(comment "$ID1" "$TOKEN_ALICE" "{\"body\":\"thanks\",\"parent\":$BOB_COMMENT}")/$(jq -r .body "$BODY")" "201/thanks"
ALICE_REPLY=$(jq -r .id "$BODY")
expect_eq "reply cooldown" "$(comment "$ID1" "$TOKEN_ALICE" "{\"body\":\"again\",\"parent\":$BOB_COMMENT}")/$(jq -r .error "$BODY")" "429/comment_cooldown"
expect_eq "comment cooldown does not block a reply" "$(comment "$ID1" "$TOKEN_BOB" "{\"body\":\"welcome\",\"parent\":$ALICE_REPLY}")" 201
expect_eq "reply to a comment of another preset" "$(comment "$ID3" "$TOKEN_DAVE" "{\"body\":\"hi\",\"parent\":$BOB_COMMENT}")/$(jq -r .error "$BODY")" "404/comment_gone"
threads() { req GET "/v1/presets/$ID1/comments" '' >/dev/null; jq -r '[.comments[] | .body + "(" + ([.replies[].body] | join(",")) + ")"] | join(",")' "$BODY"; }
expect_eq "replies share one thread" "$(threads)" "love it(),nice(),cool preset(thanks,welcome)"
expect_eq "replies are counted" "$(req GET "/v1/presets/$ID1" '')/$(jq .comments "$BODY")" "200/5"
expect_eq "other users cannot delete a comment" "$(req DELETE "/v1/presets/$ID1/comments/$BOB_COMMENT" "$TOKEN_DAVE")" 403
expect_eq "author deletes own comment" "$(req DELETE "/v1/presets/$ID1/comments/$BOB_COMMENT" "$TOKEN_BOB")" 204
expect_eq "deleting a comment deletes its replies" "$(threads)/$(req GET "/v1/presets/$ID1" '')/$(jq .comments "$BODY")" "love it(),nice()/200/2"
expect_eq "preset owner deletes a comment" "$(req DELETE "/v1/presets/$ID1/comments/$DAVE_COMMENT" "$TOKEN_ALICE")" 204
expect_eq "deleted comment is gone" "$(req DELETE "/v1/presets/$ID1/comments/$DAVE_COMMENT" "$TOKEN_ADMIN")" 404
plugin_comment() { req POST "/v1/plugins/$1/comments" "$2" -H 'Content-Type: application/json' -d "$3"; }
plugin_comments() { req GET "/v1/plugins/a.cat/comments" '' >/dev/null; jq -r '([.comments[].body] | join(",")) + "/" + (.total | tostring)' "$BODY"; }
TOKEN_PIA=$(login_as pia)
TOKEN_PETE=$(login_as pete)
TOKEN_PAM=$(login_as pam)
expect_eq "plugin without comments" "$(plugin_comments)" "/0"
expect_eq "plugin comment needs auth" "$(plugin_comment a.cat '' '{"body":"cool"}')" 401
expect_eq "comment on unlisted plugin" "$(plugin_comment b.dog "$TOKEN_PAM" '{"body":"cool"}')" 404
expect_eq "pia comments on a plugin" "$(plugin_comment a.cat "$TOKEN_PIA" '{"body":"cute"}')" 201
PIA_COMMENT=$(jq -r .id "$BODY")
expect_eq "cooldown is shared with presets" "$(comment "$ID1" "$TOKEN_PIA" '{"body":"again"}')/$(jq -r .error "$BODY")" "429/comment_cooldown"
expect_eq "pete comments on a plugin" "$(plugin_comment a.cat "$TOKEN_PETE" '{"body":"meow"}')" 201
PETE_COMMENT=$(jq -r .id "$BODY")
expect_eq "plugin comments newest first" "$(plugin_comments)" "meow,cute/2"
plugin_counts() { req GET /v1/plugins '' >/dev/null; jq -c .comments "$BODY"; }
expect_eq "plugin comment counts" "$(plugin_counts)" '{"a.cat":2}'
req POST /v1/admin/users/pete/ban "$TOKEN_ADMIN" >/dev/null
expect_eq "banned user leaves the plugin comment count" "$(plugin_counts)" '{"a.cat":1}'
req POST /v1/admin/users/pete/unban "$TOKEN_ADMIN" >/dev/null
expect_eq "others cannot delete a plugin comment" "$(req DELETE "/v1/plugins/a.cat/comments/$PIA_COMMENT" "$TOKEN_PETE")" 403
expect_eq "author deletes own plugin comment" "$(req DELETE "/v1/plugins/a.cat/comments/$PETE_COMMENT" "$TOKEN_PETE")" 204
expect_eq "plugin owner deletes a comment" "$(req DELETE "/v1/plugins/a.cat/comments/$PIA_COMMENT" "$TOKEN_ALICE")" 204
expect_eq "plugin comments are gone" "$(plugin_comments)" "/0"
expect_eq "comment on another preset's path" "$(req DELETE "/v1/presets/$ID3/comments/$CAROL_COMMENT" "$TOKEN_ADMIN")" 404
req GET "/v1/presets/$ID1/comments" '' >/dev/null
expect_eq "remaining comments" "$(jq -r '[.comments[].body] | join(",")' "$BODY")" "nice"
expect_eq "deleting evicts the detail with comments" "$(detail_comments "$ID1")/$(jq .comments "$BODY")" "nice/null/1"
expect_eq "comment count on the preset" "$(req GET "/v1/presets/$ID1" '')/$(jq .comments "$BODY")" "200/1"
list_count() { req GET '/v1/presets?author=alice&sort=new' '' >/dev/null; jq -r --arg id "$ID1" ".presets[] | select(.id == \$id) | .$1" "$BODY"; }
expect_eq "cached list has the comment count" "$(list_count comments)" 1
TOKEN_ERIN=$(login_as erin)
comment "$ID1" "$TOKEN_ERIN" '{"body":"great"}' >/dev/null
ERIN_COMMENT=$(jq -r .id "$BODY")
expect_eq "new comment evicts the detail with comments" "$(detail_comments "$ID1")" "great,nice/null"
expect_eq "new comment refreshes the cached list" "$(list_count comments)" 2
expect_eq "deleting refreshes the cached list" "$(req DELETE "/v1/presets/$ID1/comments/$ERIN_COMMENT" "$TOKEN_ERIN")/$(list_count comments)" "204/1"
LIKES_BEFORE=$(list_count likes)
req PUT "/v1/presets/$ID1/like" "$TOKEN_ERIN" >/dev/null
expect_eq "like refreshes the cached list" "$(list_count likes)" "$((LIKES_BEFORE + 1))"
req DELETE "/v1/presets/$ID1/like" "$TOKEN_ERIN" >/dev/null

echo "cron trending"
expect_eq "run scheduled handler" "$(curl -s -o /dev/null -w '%{http_code}' "$BASE/cdn-cgi/handler/scheduled")" 200
sleep 1
req GET '/v1/presets?sort=trending&tag=minimal' '' >/dev/null
expect_eq "trending puts the downloaded preset first" "$(jq -r '.presets[0].id' "$BODY")" "$ID_BOB"
expect_eq "suggestions" "$(req GET '/v1/fresh' '')" 200
expect_eq "suggestions leave out presets on the first trending page" "$(jq '.presets | length' "$BODY")" 0
expect_eq "new preset slots" "$(req GET '/v1/explore?n=4&exclude=bad!,abcdef' '')" 200
expect_eq "new preset slots leave out presets on the first trending page" "$(jq '.presets | length' "$BODY")" 0

echo "reports and moderation"
expect_eq "report needs auth" "$(req POST "/v1/presets/$ID2/report" '' -H 'Content-Type: application/json' -d '{"reason":"x"}')" 401
expect_eq "report 1" "$(req POST "/v1/presets/$ID2/report" "$TOKEN_BOB" -H 'Content-Type: application/json' -d '{"reason":"spam"}')" 204
expect_eq "report duplicate is a no-op" "$(req POST "/v1/presets/$ID2/report" "$TOKEN_BOB" -H 'Content-Type: application/json' -d '{"reason":"spam"}')" 204
expect_eq "report 2" "$(req POST "/v1/presets/$ID2/report" "$TOKEN_CAROL" -H 'Content-Type: application/json' -d '{"reason":"spam"}')" 204
req GET "/v1/presets/$ID2" '' >/dev/null
expect_eq "still visible after 2 distinct reports" "$(jq -r .id "$BODY")" "$ID2"
expect_eq "report 3" "$(req POST "/v1/presets/$ID2/report" "$TOKEN_DAVE" -H 'Content-Type: application/json' -d '{"reason":"spam"}')" 204
expect_eq "hidden after 3 reports (anonymous)" "$(req GET "/v1/presets/$ID2" '')" 404
expect_eq "hidden detail with comments (anonymous)" "$(req GET "/v1/presets/$ID2?comments=1" '')" 404
expect_eq "owner still sees hidden preset" "$(req GET "/v1/presets/$ID2" "$TOKEN_ALICE")/$(jq .hidden "$BODY")" "200/true"
req GET '/v1/presets?author=alice&sort=new' '' >/dev/null
expect_eq "hidden preset left the list" "$(jq '.presets | length' "$BODY")" 2
expect_eq "non-admin cannot unhide" "$(req POST "/v1/admin/presets/$ID2/unhide" "$TOKEN_BOB")" 403
expect_eq "admin unhide" "$(req POST "/v1/admin/presets/$ID2/unhide" "$TOKEN_ADMIN")" 204
expect_eq "visible again" "$(req GET "/v1/presets/$ID2" '')" 200
expect_eq "admin hide" "$(req POST "/v1/admin/presets/$ID2/hide" "$TOKEN_ADMIN")" 204
expect_eq "hidden again" "$(req GET "/v1/presets/$ID2" '')" 404
expect_eq "admin unhide unknown" "$(req POST "/v1/admin/presets/zzzzzzzzzz/unhide" "$TOKEN_ADMIN")" 404

echo "ban"
status=$(upload "$TOKEN_CAROL" "Carol preset" 13 14)
expect_eq "carol upload before ban" "$status" 201
ID_CAROL=$(jq -r .id "$BODY")
CAROL_PRESET_URL=$(jq -r .presetUrl "$BODY")
expect_eq "non-admin cannot ban" "$(req POST /v1/admin/users/bob/ban "$TOKEN_ALICE")" 403
expect_eq "admin cannot ban admin" "$(req POST /v1/admin/users/admin/ban "$TOKEN_ADMIN")" 403
expect_eq "admin bans carol" "$(req POST /v1/admin/users/carol/ban "$TOKEN_ADMIN")/$(jq -c '[.banned, .deleted, .remaining]' "$BODY")" "200/[true,1,0]"
expect_eq "carol preset detail gone after ban" "$(req GET "/v1/presets/$ID_CAROL" '')" 404
expect_eq "carol preset file gone after ban" "$(curl -s -o /dev/null -w '%{http_code}' "$CAROL_PRESET_URL")" 404
expect_eq "banned user cannot comment" "$(comment "$ID1" "$TOKEN_CAROL" '{"body":"hey"}')/$(jq -r .error "$BODY")" "403/banned"
req GET "/v1/presets/$ID1/comments" '' >/dev/null
expect_eq "banned user's comments are hidden" "$(jq '.comments | length' "$BODY")" 0
expect_eq "banned user's comments leave the count" "$(req GET "/v1/presets/$ID1" '')/$(jq .comments "$BODY")" "200/0"
expect_eq "banned user cannot like" "$(req PUT "/v1/presets/$ID1/like" "$TOKEN_CAROL")/$(jq -r .error "$BODY")" "403/banned"
expect_eq "banned user cannot upload" "$(upload "$TOKEN_CAROL" "Carol" 11 12)/$(jq -r .error "$BODY")" "403/banned"
expect_eq "banned user can still view presets" "$(req GET "/v1/presets/$ID1" "$TOKEN_CAROL")" 200
expect_eq "banned user can still record download" "$(curl -s -o /dev/null -w '%{http_code}' -X POST -H 'CF-Connecting-IP: 203.0.113.9' "$BASE/v1/presets/$ID1/download")" 204
req GET /v1/me "$TOKEN_CAROL" >/dev/null
expect_eq "banned flag in /v1/me" "$(jq .banned "$BODY")" true
expect_eq "admin unbans carol" "$(req POST /v1/admin/users/carol/unban "$TOKEN_ADMIN")" 204
expect_eq "unbanned can like" "$(req PUT "/v1/presets/$ID1/like" "$TOKEN_CAROL")" 200

echo "delete"
expect_eq "delete needs auth" "$(req DELETE "/v1/presets/$ID1" '')" 401
expect_eq "non-owner cannot delete" "$(req DELETE "/v1/presets/$ID1" "$TOKEN_BOB")" 403
expect_eq "owner deletes" "$(req DELETE "/v1/presets/$ID1" "$TOKEN_ALICE")" 204
expect_eq "detail gone" "$(req GET "/v1/presets/$ID1" '')" 404
expect_eq "preset.json gone" "$(curl -s -o /dev/null -w '%{http_code}' "$PRESET_URL")" 404
expect_eq "wallpaper gone" "$(curl -s -o /dev/null -w '%{http_code}' "$WALLPAPER_URL")" 404
expect_eq "preview gone" "$(curl -s -o /dev/null -w '%{http_code}' "$PREVIEW_URL")" 404
req GET /v1/me "$TOKEN_ALICE" >/dev/null
expect_eq "live quota freed" "$(jq .quota.live "$BODY")" 2
expect_eq "admin deletes anyone's preset" "$(req DELETE "/v1/presets/$ID_BOB" "$TOKEN_ADMIN")" 204
req GET '/v1/presets?sort=new' '' >/dev/null
expect_eq "list reflects deletions after cache version bump" "$(jq '.presets | map(.id) | sort | join(",")' "$BODY")" "\"$(printf '%s\n' "$ID3" | sort | tr '\n' ',' | sed 's/,$//')\""

echo "logout"
expect_eq "logout" "$(req POST /v1/auth/logout "$TOKEN_DAVE")" 204
expect_eq "session invalid after logout" "$(req GET /v1/me "$TOKEN_DAVE")" 401

echo "live wallpapers"
TOKEN_VERA=$(login_as vera)
fake_video() {
  { printf '\x00\x00\x00\x18ftypisom\x00\x00\x02\x00'; head -c "$2" /dev/urandom; } > "$1"
}
fake_video "$WORK/small.mp4" 1048576
fake_video "$WORK/big.mp4" $((25 * 1024 * 1024))
fake_video "$WORK/huge.mp4" $((50 * 1024 * 1024))
"$IMG_CMD" -size 1600x900 xc:none -fill white -draw 'rectangle 0,0 1600,40' "PNG32:$WORK/overlay.png"
head -c 4096 /dev/urandom > "$WORK/notvideo.mp4"
small_sha=$(sha256sum "$WORK/small.mp4" | cut -d' ' -f1)
big_sha=$(sha256sum "$WORK/big.mp4" | cut -d' ' -f1)
status=$(upload "$TOKEN_VERA" "Too big" 30 30 -F "video=@$WORK/huge.mp4;type=video/mp4" \
  --form-string "videoSha256=$(sha256sum "$WORK/huge.mp4" | cut -d' ' -f1)")
expect_eq "video over 50 MB rejected" "$status/$(jq -r .error "$BODY")" "413/too_large"
status=$(upload "$TOKEN_VERA" "Not a video" 31 31 -F "video=@$WORK/notvideo.mp4;type=video/mp4" \
  --form-string "videoSha256=$(sha256sum "$WORK/notvideo.mp4" | cut -d' ' -f1)")
expect_eq "non-video rejected" "$status/$(jq -r .error "$BODY")" "422/invalid_video"
status=$(upload "$TOKEN_VERA" "Bad hash" 32 32 -F "video=@$WORK/small.mp4;type=video/mp4" --form-string "videoSha256=$big_sha")
expect_eq "video hash mismatch rejected" "$status/$(jq -r .error "$BODY")" "422/invalid_video"
status=$(upload "$TOKEN_VERA" "Live" 33 33 -F "video=@$WORK/small.mp4;type=video/mp4" --form-string "videoSha256=$small_sha" \
  -F "overlay=@$WORK/overlay.png;type=image/png")
expect_eq "live upload" "$status" 201
LIVE=$(jq -r .id "$BODY")
expect_eq "wallpaper stays a jpg" "$(jq -r .wallpaperUrl "$BODY")" "$BASE/dev-files/releases/p-$LIVE/wallpaper.jpg"
expect_eq "video url" "$(jq -r .videoUrl "$BODY")" "$BASE/dev-files/releases/p-$LIVE/video.mp4"
expect_eq "overlay url" "$(jq -r .overlayUrl "$BODY")" "$BASE/dev-files/releases/p-$LIVE/overlay.png"
expect_eq "video flag" "$(jq -r .video "$BODY")" true
curl -s -o "$WORK/got.mp4" -w '%{content_type}' "$BASE/dev-files/releases/p-$LIVE/video.mp4" >"$WORK/ct"
expect_eq "video content type" "$(cat "$WORK/ct")" video/mp4
expect_eq "video bytes match" "$(sha256sum "$WORK/got.mp4" | cut -d' ' -f1)" "$small_sha"
curl -s -o "$WORK/stored.json" "$BASE/dev-files/presets/$LIVE/preset.json"
expect_eq "stored video metadata" "$(jq -c '[.video.file, .video.sha256, .wallpaper.file]' "$WORK/stored.json")" "[\"video.mp4\",\"$small_sha\",\"wallpaper.jpg\"]"
status=$(upload "$TOKEN_VERA" "Live again" 34 33 -F "video=@$WORK/small.mp4;type=video/mp4" --form-string "videoSha256=$small_sha")
expect_eq "same video and widgets is a duplicate" "$status/$(jq -r .error "$BODY")" "409/duplicate"
status=$(upload "$TOKEN_VERA" "Big live" 35 35 -F "video=@$WORK/big.mp4;type=video/mp4" --form-string "videoSha256=$big_sha")
expect_eq "25 MB video upload" "$status" 201
BIG=$(jq -r .id "$BODY")
curl -s -o "$WORK/gotbig.mp4" "$BASE/dev-files/releases/p-$BIG/video.mp4"
expect_eq "chunked video bytes match" "$(sha256sum "$WORK/gotbig.mp4" | cut -d' ' -f1)" "$big_sha"
expect_eq "image preset has no video" "$(req GET "/v1/presets/$ID3" '' >/dev/null; jq -c '[.video, .videoUrl, .overlayUrl]' "$BODY")" "[false,null,null]"
expect_eq "delete live preset" "$(req DELETE "/v1/presets/$BIG" "$TOKEN_VERA")" 204
expect_eq "chunked video gone" "$(curl -s -o /dev/null -w '%{http_code}' "$BASE/dev-files/releases/p-$BIG/video.mp4")" 404
req GET /v1/me "$TOKEN_VERA" >/dev/null
expect_eq "me counts video presets apart from images" "$(jq -c '[.quota.live, .quota.today, .quota.liveVideo, .quota.videosToday, .quota.videoToday]' "$BODY")" "[0,0,1,2,$((1048592 + 25 * 1024 * 1024 + 16))]"
fake_video "$WORK/extra.mp4" 1024
status=$(upload "$TOKEN_VERA" "Extra live" 41 41 -F "video=@$WORK/extra.mp4;type=video/mp4" \
  --form-string "videoSha256=$(sha256sum "$WORK/extra.mp4" | cut -d' ' -f1)")
expect_eq "daily video preset quota" "$status/$(jq -r .error "$BODY")" "429/quota_video"
status=$(upload "$TOKEN_VERA" "Image still fine" 37 37)
expect_eq "image uploads unaffected by video quota" "$status" 201

echo "fonts"
TOKEN_FIONA=$(login_as fiona)
{ printf '\x00\x01\x00\x00'; head -c 2048 /dev/urandom; } > "$WORK/font.ttf"
{ printf 'wOFF'; head -c 2048 /dev/urandom; } > "$WORK/notfont.ttf"
font_sha=$(sha256sum "$WORK/font.ttf" | cut -d' ' -f1)
status=$(FONT_FAMILY="My Font" upload "$TOKEN_FIONA" "Bad font" 50 50 -F "font=@$WORK/notfont.ttf")
expect_eq "non-font rejected" "$status/$(jq -r .error "$BODY")" "422/invalid_font"
status=$(FONT_FAMILY="My Font" upload "$TOKEN_FIONA" "With font" 51 51 -F "font=@$WORK/font.ttf")
expect_eq "upload with font" "$status" 201
FONTED=$(jq -r .id "$BODY")
curl -s -o "$WORK/stored.json" "$BASE/dev-files/presets/$FONTED/preset.json"
expect_eq "stored font metadata" "$(jq -c '[.font.file, .font.sha256, .font.url, .settings.theme.fontFamily]' "$WORK/stored.json")" \
  "[\"font.ttf\",\"$font_sha\",\"$BASE/dev-files/releases/p-$FONTED/font.ttf\",\"My Font\"]"
curl -s -o "$WORK/got.ttf" -w '%{content_type}' "$BASE/dev-files/releases/p-$FONTED/font.ttf" >"$WORK/ct"
expect_eq "font content type" "$(cat "$WORK/ct")" font/ttf
expect_eq "font bytes match" "$(sha256sum "$WORK/got.ttf" | cut -d' ' -f1)" "$font_sha"
status=$(upload "$TOKEN_FIONA" "Font without family" 52 52 -F "font=@$WORK/font.ttf")
expect_eq "font ignored without a font family" "$status/$(curl -s "$BASE/dev-files/presets/$(jq -r .id "$BODY")/preset.json" | jq 'has("font")')" "201/false"
expect_eq "delete preset with font" "$(req DELETE "/v1/presets/$FONTED" "$TOKEN_FIONA")" 204
expect_eq "font gone" "$(curl -s -o /dev/null -w '%{http_code}' "$BASE/dev-files/releases/p-$FONTED/font.ttf")" 404

echo "video widgets"
TOKEN_CLARA=$(login_as clara)
fake_video "$WORK/clip.mp4" 4096
fake_video "$WORK/bigclip.mp4" $((10 * 1024 * 1024))
fake_video "$WORK/clip9.mp4" $((9 * 1024 * 1024))
clip_sha=$(sha256sum "$WORK/clip.mp4" | cut -d' ' -f1)
status=$(WITH_CLIP=1 upload "$TOKEN_CLARA" "Big clip" 60 60 -F "clip-0=@$WORK/bigclip.mp4;type=video/mp4")
expect_eq "video widget over 10 MB rejected" "$status/$(jq -r .error "$BODY")" "413/too_large"
status=$(WITH_CLIP=1 upload "$TOKEN_CLARA" "Bad clip" 61 61 -F "clip-0=@$WORK/notvideo.mp4;type=video/mp4")
expect_eq "non-video widget clip rejected" "$status/$(jq -r .error "$BODY")" "422/invalid_video"
status=$(WITH_CLIP=1 upload "$TOKEN_CLARA" "With clip" 62 62 -F "clip-0=@$WORK/clip.mp4;type=video/mp4")
expect_eq "upload with video widget" "$status" 201
CLIPPED=$(jq -r .id "$BODY")
expect_eq "clip preset counts as image preset" "$(jq -r .video "$BODY")" false
curl -s -o "$WORK/stored.json" "$BASE/dev-files/presets/$CLIPPED/preset.json"
expect_eq "stored clip metadata" "$(jq -c '[.clips["clip-0"].file, .clips["clip-0"].sha256, (.widgets[] | select(.type == "video") | [.wClip, has("imagePath")])]' "$WORK/stored.json")" \
  "[\"clip-0.mp4\",\"$clip_sha\",[\"clip-0\",false]]"
curl -s -o "$WORK/gotclip.mp4" -w '%{content_type}' "$BASE/dev-files/releases/p-$CLIPPED/clip-0.mp4" >"$WORK/ct"
expect_eq "clip content type" "$(cat "$WORK/ct")" video/mp4
expect_eq "clip bytes match" "$(sha256sum "$WORK/gotclip.mp4" | cut -d' ' -f1)" "$clip_sha"
status=$(WITH_CLIP=1 upload "$TOKEN_CLARA" "No clip file" 63 63)
expect_eq "video widget without its clip keeps the widget" "$status/$(curl -s "$BASE/dev-files/presets/$(jq -r .id "$BODY")/preset.json" | jq -c '[has("clips"), (.widgets[] | select(.type == "video") | has("wClip"))]')" "201/[false,false]"
nine=()
for n in 0 1 2 3 4 5 6 7 8 9; do nine+=(-F "clip-$n=@$WORK/clip9.mp4;type=video/mp4"); done
status=$(WITH_CLIP=10 upload "$TOKEN_CLARA" "Ten clips" 64 64 "${nine[@]}")
expect_eq "upload with ten video widgets" "$status" 201
status=$(WITH_CLIP=2 upload "$TOKEN_CLARA" "Over clip quota" 65 65 "${nine[@]:0:4}")
expect_eq "daily video widget quota" "$status/$(jq -r .error "$BODY")" "429/quota_clip"
expect_eq "me reports clip bytes" "$(req GET /v1/me "$TOKEN_CLARA" >/dev/null; jq -c '[.quota.clipToday, .quota.maxClipPerDay, .quota.videoToday]' "$BODY")" "[$((4112 + 10 * (9 * 1024 * 1024 + 16))),$((100 * 1024 * 1024)),0]"
expect_eq "delete preset with clip" "$(req DELETE "/v1/presets/$CLIPPED" "$TOKEN_CLARA")" 204
expect_eq "clip gone" "$(curl -s -o /dev/null -w '%{http_code}' "$BASE/dev-files/releases/p-$CLIPPED/clip-0.mp4")" 404

echo "plugins"
TOKEN_PAULA=$(login_as paula)
expect_eq "upload with plugins" "$(WITH_PLUGINS=1 upload "$TOKEN_PAULA" "With plugins" 70 70)" 201
expect_eq "detail names listed plugins" "$(jq -c .plugins "$BODY")" '[{"id":"a.cat","name":"Cat"}]'
curl -s -o "$WORK/stored.json" "$(jq -r .presetUrl "$BODY")"
expect_eq "stored preset keeps only listed plugins" "$(jq -c '[.plugins, .settings.bar.modules.left, [.widgets[].type]]' "$WORK/stored.json")" '[[{"id":"a.cat","name":"Cat"}],["left","p:a.cat/whiskas"],["clock","notes","p:a.cat/bed"]]'
kill "$REGISTRY_PID"; wait "$REGISTRY_PID" 2>/dev/null; REGISTRY_PID=""
expect_eq "unreachable registry stops an upload with plugins" "$(WITH_PLUGINS=1 upload "$TOKEN_PAULA" "No registry" 71 71)/$(jq -r .error "$BODY")" "502/registry_failed"
expect_eq "upload without plugins needs no registry" "$(upload "$TOKEN_PAULA" "Plain" 72 72)/$(jq -c .plugins "$BODY")" "201/[]"

echo
echo "passed: $PASS  failed: $FAIL"
if grep -qiE "error|exception" "$LOG" 2>/dev/null; then
  echo "(wrangler log contains lines matching error/exception)"
  grep -iE "error|exception" "$LOG" | head -10
fi
[ "$FAIL" -eq 0 ]
