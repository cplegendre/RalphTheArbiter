#!/usr/bin/env bash
# tests/fuzz.sh
#
# Deterministic fuzzing harness for Ralph Translator.
# Generates random-but-reproducible inputs and checks
# semantic equivalence between src_A (Bash) and src_B (Python).
#
# This script is intended to be *called from* oracles/behavior.sh.
#
# It MUST be deterministic.

set -euo pipefail

# -------------------------------
# Configuration
# -------------------------------

ITERATIONS=50          # number of fuzz cases
MAX_LINES=20           # max lines per file
MAX_LINE_LEN=80        # max chars per line
SEED=1337              # change only if you want a new fuzz corpus

SRC_A="src_A/program.sh"
SRC_B="src_B/program.py"

# -------------------------------
# Deterministic RNG
# -------------------------------

rand() {
  # POSIX-ish deterministic RNG using awk
  awk -v seed="$SEED" '
    BEGIN {
      srand(seed + NR)
      print int(rand() * 2147483647)
    }
  '
}

rand_range() {
  local max="$1"
  echo "$(($(rand) % max))"
}

# -------------------------------
# Temporary workspace
# -------------------------------

TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

# -------------------------------
# Input generation
# -------------------------------

gen_line() {
  local len
  len="$(($(rand_range "$MAX_LINE_LEN") + 1))"

  # Generate printable ASCII + whitespace (no NULs)
  tr -dc 'A-Za-z0-9 _-+=.,:/@' </dev/urandom | head -c "$len"
}

gen_file() {
  local path="$1"
  local lines
  lines="$(($(rand_range "$MAX_LINES") + 1))"

  : >"$path"
  for _ in $(seq 1 "$lines"); do
    gen_line >>"$path"
    printf '\n' >>"$path"
  done
}

# -------------------------------
# Single equivalence run
# -------------------------------

run_case() {
  local input="$1"

  local out_a="$TMPDIR/out_a.txt"
  local err_a="$TMPDIR/err_a.txt"
  local code_a="$TMPDIR/code_a.txt"

  local out_b="$TMPDIR/out_b.txt"
  local err_b="$TMPDIR/err_b.txt"
  local code_b="$TMPDIR/code_b.txt"

  # Run Bash version
  if bash "$SRC_A" "$input" >"$out_a" 2>"$err_a"; then
    echo 0 >"$code_a"
  else
    echo $? >"$code_a"
  fi

  # Run Python version
  if python3 "$SRC_B" "$input" >"$out_b" 2>"$err_b"; then
    echo 0 >"$code_b"
  else
    echo $? >"$code_b"
  fi

  diff -u "$out_a" "$out_b"
  diff -u "$err_a" "$err_b"
  diff -u "$code_a" "$code_b"
}

# -------------------------------
# Fuzz loop
# -------------------------------

for i in $(seq 1 "$ITERATIONS"); do
  input="$TMPDIR/input_$i.txt"
  gen_file "$input"
  run_case "$input"
done

echo "fuzz.sh: $ITERATIONS deterministic fuzz cases passed"

