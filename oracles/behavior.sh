#!/usr/bin/env bash
# oracles/behavior.sh
#
# Behavioral equivalence oracle.
# Compares stdout, stderr, and exit codes between src_A and src_B.
# Enforces timeouts and closed stdin to prevent hangs.

set -euo pipefail
#set -x

SRC_A="src_A/program.sh"
SRC_B="src_B/program.py"

TIMEOUT_SEC=5

TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

run_pair() {
  local input="$1"

  local out_a="$TMPDIR/out_a.txt"
  local err_a="$TMPDIR/err_a.txt"
  local code_a="$TMPDIR/code_a.txt"

  local out_b="$TMPDIR/out_b.txt"
  local err_b="$TMPDIR/err_b.txt"
  local code_b="$TMPDIR/code_b.txt"

  # ---------------------------
  # Run Bash version
  # ---------------------------

  if timeout "${TIMEOUT_SEC}s" bash "$SRC_A" "$input" </dev/null >"$out_a" 2>"$err_a"; then
    echo 0 >"$code_a"
  else
    echo $? >"$code_a"
  fi

  # ---------------------------
  # Run Python version
  # ---------------------------

  if timeout "${TIMEOUT_SEC}s" python3 "$SRC_B" "$input" </dev/null >"$out_b" 2>"$err_b"; then
    echo 0 >"$code_b"
  else
    echo $? >"$code_b"
  fi

  # ---------------------------
  # Compare results
  # ---------------------------

  diff -u "$out_a" "$out_b"
  diff -u "$err_a" "$err_b"
  diff -u "$code_a" "$code_b"
}

# ---------------------------
# Fixture-driven tests
# ---------------------------

for f in tests/fixtures/*; do
  echo "Testing fixture: $f"
  run_pair "$f"
done

echo "behavior.sh: all behavioral equivalence tests passed"

