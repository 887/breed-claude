#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/state" "$TMP/repo"

cat > "$TMP/bin/tmux" <<'EOF'
#!/bin/sh
if [ "$1" = has-session ]; then
    exit 1
fi
exit 0
EOF

cat > "$TMP/bin/df" <<'EOF'
#!/bin/sh
printf 'Filesystem 1G-blocks Used Available Capacity Mounted on\n/dev/test 200 1 199 1%% /\n'
EOF

cat > "$TMP/bin/memory_pressure" <<'EOF'
#!/bin/sh
printf 'System-wide memory free percentage: 50%%\n'
EOF

cat > "$TMP/bin/sleep" <<'EOF'
#!/bin/sh
exit 0
EOF

cat > "$TMP/bin/python3" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$OPSTORE_CALL_LOG"
case "$2" in
    --check)
        printf '%s: op_store 6 GiB, limit 5 GiB OVER\n' "$3"
        exit 1
        ;;
    --execute)
        printf 'daily maintenance complete\n'
        exit 0
        ;;
esac
exit 2
EOF

chmod +x "$TMP/bin/tmux" "$TMP/bin/df" "$TMP/bin/memory_pressure" "$TMP/bin/sleep" "$TMP/bin/python3"

OUTPUT="$(PATH="$TMP/bin:$PATH" \
    OPSTORE_CALL_LOG="$TMP/calls.log" \
    WATCH_JJ_REPOS="$TMP/repo" \
    WATCH_JJ_MAINTENANCE_TOOL="$TMP/maintenance.py" \
    WATCH_JJ_CHECK_GAP=0 \
    WATCH_STATE_DIR="$TMP/state" \
    WATCH_TICK=0 \
    "$ROOT/watch-elves.sh" "$TMP/report" dead-session)"

printf '%s\n' "$OUTPUT" | grep -q 'OP-STORE-OVER' || {
    printf 'watcher did not alert on an over-limit op store\n' >&2
    exit 1
}
printf '%s\n' "$OUTPUT" | grep -q 'OP-STORE-DAILY-TRIM-DONE' || {
    printf 'watcher did not run the daily trim after quiescence\n' >&2
    exit 1
}
[ "$(grep -c ' --execute --quiesced ' "$TMP/calls.log")" -eq 1 ] || {
    printf 'watcher did not schedule exactly one quiesced trim\n' >&2
    exit 1
}
[ "$(printf '%s\n' "$OUTPUT" | grep -c 'OP-STORE-OVER')" -eq 1 ] || {
    printf 'watcher repeated an unchanged over-limit alert\n' >&2
    exit 1
}
