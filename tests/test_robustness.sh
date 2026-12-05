#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
JAAW_BIN="$PROJECT_ROOT/bin/jaaw"

echo "=== Running JAAW Robustness Test Suite ==="

TEST_TMP="$(mktemp -d /tmp/jaaw-robust.XXXXXX)"
trap 'rm -rf "$TEST_TMP"' EXIT

export XDG_CONFIG_HOME="$TEST_TMP/config"
export CONFIG_DIR="$XDG_CONFIG_HOME/jaaw"
export ALIAS_FILE="$CONFIG_DIR/aliases.tsv"
export HISTORY_FILE="$CONFIG_DIR/devices.tsv"
mkdir -p "$CONFIG_DIR"

# 1. SCRCPY_ARGS must be split, never evaluated
echo "[1] Testing SCRCPY_ARGS is not eval'd..."
(
    # shellcheck disable=SC1090
    source "$JAAW_BIN"
    export TEST_TMP
    # shellcheck disable=SC2034
    SCRCPY_ARGS="x); touch $TEST_TMP/PWNED; #"
    scrcpy() { :; }
    # shellcheck disable=SC2034
    LAUNCH_SCRCPY=true
    maybe_launch_scrcpy dummy
)
sleep 0.2
if [ -e "$TEST_TMP/PWNED" ]; then
    echo "FAIL: SCRCPY_ARGS was executed as shell code!"
    exit 1
fi

# 2. jaaw use output must be safe for eval
echo "[2] Testing jaaw use escapes alias target..."
"$JAAW_BIN" alias set evil 'a"; echo PWNED; #' >/dev/null
USE_OUT=$("$JAAW_BIN" use evil 2>/dev/null)
if [[ "$USE_OUT" != *'export ANDROID_SERIAL="a\"; echo PWNED; #"'* ]]; then
    echo "FAIL: jaaw use output not escaped: $USE_OUT"
    exit 1
fi
if grep -q '^PWNED$' < <(eval "$USE_OUT" 2>/dev/null); then
    echo "FAIL: jaaw use output executed injected command!"
    exit 1
fi

# 3. alias rm must treat names literally, not as regex
echo "[3] Testing alias rm rejects regex-like names..."
if "$JAAW_BIN" alias rm '.*' >/dev/null 2>&1; then
    echo "FAIL: alias rm accepted a regex pattern"
    exit 1
fi
if ! grep -q '^evil' "$ALIAS_FILE"; then
    echo "FAIL: alias rm removed an unrelated entry"
    exit 1
fi

# 4. -t must be a positive integer
echo "[4] Testing timeout validation..."
if "$JAAW_BIN" -t abc -d >/dev/null 2>&1; then
    echo "FAIL: invalid timeout was accepted"
    exit 1
fi

# 5. mDNS TXT parser keeps model names with spaces
echo "[5] Testing TXT record parsing with spaces..."
PARSED=$(bash -c "source '$JAAW_BIN'; parse_txt_record '\"api=36.0\" \"name=POCO X3 Pro\"'")
if [ "$PARSED" != "POCO X3 Pro|36.0" ]; then
    echo "FAIL: expected 'POCO X3 Pro|36.0', got: $PARSED"
    exit 1
fi

# 6. Uninstaller snippet removal must preserve user config after legacy block
echo "[6] Testing legacy snippet cleanup preserves following lines..."
cat > "$TEST_TMP/rc" <<'EOF'
# user config before
export FOO=bar
# jaaw smart adb wrapper & completion for Zsh
adb() {
    command adb "$@"
}

if (( $+functions[compdef] )); then
    compdef _jaaw_adb_complete adb 2>/dev/null || true
fi
# user config after
export PATH="$HOME/bin:$PATH"
EOF
sed -n "/^    awk '/,/^    ' \"\\\$file\"/p" "$PROJECT_ROOT/uninstall.sh" \
    | sed '1d;$d' > "$TEST_TMP/clean.awk"
awk -f "$TEST_TMP/clean.awk" "$TEST_TMP/rc" > "$TEST_TMP/rc.out"
if ! grep -q '^export PATH=' "$TEST_TMP/rc.out" || ! grep -q '^# user config after' "$TEST_TMP/rc.out"; then
    echo "FAIL: legacy cleanup removed user configuration"
    cat "$TEST_TMP/rc.out"
    exit 1
fi

# 7. Old adb (no `adb pair`) must be rejected early with a clear error
echo "[7] Testing adb capability guard..."
mkdir -p "$TEST_TMP/oldadb"
printf '#!/usr/bin/env bash\necho "adb: unknown command $1" >&2\nexit 1\n' > "$TEST_TMP/oldadb/adb"
chmod +x "$TEST_TMP/oldadb/adb"
if PATH="$TEST_TMP/oldadb:$PATH" "$JAAW_BIN" -p >/dev/null 2>&1; then
    echo "FAIL: an adb without 'adb pair' was accepted"
    exit 1
fi

echo ""
echo "=== ALL ROBUSTNESS TESTS PASSED! ==="
