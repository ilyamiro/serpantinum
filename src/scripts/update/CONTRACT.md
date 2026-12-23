# Serpantinum update engine contract

This document describes the frozen contract between a running Serpantinum release and any future release it downloads. Everything outside this contract may evolve freely in later releases because the running version bootstraps the new release's own update engine to stage and classify the update.

## Frozen bootstrap contract

1. **Manifest URL**
   - Default: `https://github.com/ilyamiro/serpantinum/releases/latest/download/manifest.json`
   - Override: `SERPANTINUM_UPDATE_URL`

2. **Frozen manifest keys** (meaning and types must never break across manifest formats)
   - `format`: positive integer (`1`, `2`, ...)
   - `version`: strict `X.Y.Z` string
   - `files_base`: base URL ending in `/` from which release files are fetched
   - `engine.entry`: relative path inside the release tree to the engine entry point (for example `src/scripts/update/engine.py`)
   - `engine.files`: non-empty list of relative file paths required to run `engine.entry` (must include `engine.entry`)
   - `files[path].sha256` and `files[path].mode` (`"644"` or `"755"`) for every path listed in `engine.files`

3. **Frozen `stage` subcommand**
   The running engine downloads and SHA-256 verifies every file in `engine.files`, places them in `${XDG_CACHE_HOME:-$HOME/.cache}/serpantinum/update/engine-<version>/`, and invokes:

   ```sh
   python3 -I <cache>/engine-<version>/<engine.entry> stage \
     --manifest <path to downloaded manifest.json> \
     --base <install base directory> \
     --state <state directory> \
     --origin <self|cli>
   ```

   Because `-I` isolates Python and removes the script directory from `sys.path`, `engine.entry` must insert its own directory onto `sys.path` before importing sibling modules. Exit codes are passed through directly (`0` on success, `75` when the update lock is held, non-zero on error), and the bootstrapped engine owns writing `<state>/update/status.json`.

## Test hooks

These environment variables are read only by the update engine and shell integration for automated tests and VM scenarios:

| Variable | Effect | Default |
|---|---|---|
| `SERPANTINUM_UPDATE_URL` | Override manifest URL | `https://github.com/ilyamiro/serpantinum/releases/latest/download/manifest.json` |
| `SERPANTINUM_TELEMETRY_URL` | Override telemetry endpoint | Production Cloudflare worker URL |
| `SERPANTINUM_UPDATE_CHECK_INTERVAL` | Seconds between background checks | `3600` |
| `SERPANTINUM_UPDATE_CONFIRM_DELAY` | Seconds after shell load before `confirm` | `20` |
| `SERPANTINUM_UPDATE_CRASH_WINDOW` | Crash-guard window in seconds | `30` |
| `SERPANTINUM_SYSTEM_PREFIX` | Override `/usr/local` link prefix in host tests | `/usr/local` |
| `SERPANTINUM_OS_RELEASE` | Override `/etc/os-release` path in host tests | `/etc/os-release` |
| `SERPANTINUM_DAEMON_PID_FILE` | Override the daemon PID file path in host tests | `$XDG_RUNTIME_DIR/serpantinumd.pid` |

## Start confirmation

A new tree stays unconfirmed until the shell has run for `SERPANTINUM_UPDATE_CONFIRM_DELAY` seconds. It is rolled back with one of these reasons:

- `start_failed`: Quickshell exited on its own within the crash window while the session was still alive. The log line includes its exit code.
- `never_confirmed`: two earlier starts ended without a confirmation.

A start that is stopped on purpose within the crash window (restart, logout, reboot, or a `SIGHUP`, `SIGINT` or `SIGTERM` sent to Quickshell) leaves a `clean_stop` marker in the update state directory, and the next `preflight` takes that start off the count.

When both trees have the same version, `rolled_back_from` and `rolled_back_to` also name the commits, for example `2.7.3 (f231d6a)`.

## Migrations note

Rollback switches `current` back to `previous` without undoing already-applied migrations. Migration scripts must back up every file they modify (using `backup_file` from `migrate_lib.sh`) and keep user configuration readable by the previous release whenever possible.
