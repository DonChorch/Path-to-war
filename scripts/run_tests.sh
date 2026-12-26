#!/usr/bin/env bash
# Equivalente de run_tests.ps1 para Linux, macOS y Git Bash.
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
godot="${GODOT:-godot}"
step() {
  local name="$1"; shift
  local out code
  out="$("$godot" --headless --path "$root" "$@" 2>&1)"; code=$?
  if [ $code -ne 0 ] || grep -v 'TLS handshake error' <<<"$out" | grep -qE 'SCRIPT ERROR|Parse Error|Assertion failed|^ *ERROR:|FALLO|ObjectDB instances leaked'; then
    tail -40 <<<"$out"; echo "FALLA: $name (codigo $code)"; exit 1
  fi
  grep -E '^(OK|HUMO|RED|SIM|ESTRES)' <<<"$out"
}
step importacion --import
step unitarias -s tests/run_tests.gd
[ -f "$root/tests/smoke.gd" ] && step humo --fixed-fps 60 -s tests/smoke.gd
step red -s tests/net_play.gd
[ "${1:-}" = "--stress" ] && step estres -s tests/stress.gd
echo 'TODO VERDE'
