#!/usr/bin/env bash
# Test harness for manual or CI experimentation.
# Not part of RalphTheArbiter's authoritative control logic.
set -euo pipefail

OUT1=$(./count-lines.sh test/empty.txt)
OUT2=$(./count-lines.sh test/mixed.txt)
OUT3=$(./count-lines.sh test/multi1.txt test/multi2.txt)

[ "$OUT1" = "0" ]
[ "$OUT2" = "2" ]
[ "$OUT3" = "3" ]

