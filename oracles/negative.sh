#!/usr/bin/env bash
set -euo pipefail
#set -x
date >&2
TARGET="src_B/program.py"

echo "Negative check: forbidden imports / delegation"

if grep -nE 'subprocess\.|import subprocess' "$TARGET"; then
  echo "ERROR: subprocess usage is forbidden" >&2
  exit 1
fi

if grep -nE 'os\.system|bash -c|/bin/bash|sh -c' "$TARGET"; then
  echo "ERROR: shell delegation is forbidden" >&2
  exit 1
fi

if grep -nE '\beval\(|\bexec\(' "$TARGET"; then
  echo "ERROR: eval/exec is forbidden" >&2
  exit 1
fi

echo "Negative checks passed"
date >&2
