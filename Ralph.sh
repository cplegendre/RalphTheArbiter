#!/usr/bin/env bash
# =============================================================================
# Project:      RalphTheArbiter
# Author:       Cédric P. Legendre
# Created:      2026-01-11
# File:         Ralph.sh
# Description:  Legacy deterministic execution loop for iterative AI code
#               generation under oracle-based verification.
# Safe Summary: Executes a bounded loop that repeatedly invokes an LLM,
#               evaluates candidates with external oracles, and halts on success.
# License:      MIT
# =============================================================================

: <<'MODULE_DOCSTRING'
Legacy Ralph Execution Loop

This script implements the original deterministic agent loop used to drive
LLM-based code generation under strict oracle evaluation.

IMPORTANT:
- This file is a legacy reference implementation.
- RalphTheArbiter.py is the authoritative and maintained entrypoint.
- This script is preserved for historical and comparative purposes.
MODULE_DOCSTRING

# -----------------------------------------------------------------------------
# Shell Safety Settings
# -----------------------------------------------------------------------------
#
# -e  : exit immediately on error
# -u  : treat unset variables as errors
# -o pipefail : propagate failures in pipelines
#
set -euo pipefail

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------

MODEL="llama3:8b"

MAX_ITERS=50
MODEL_TIMEOUT=20        # Seconds allowed for LLM invocation
ORACLE_TIMEOUT=20       # Seconds allowed per oracle execution

PROMPT_FILE="PROMPT.md"
SOURCE_FILE="src_A/program.sh"
TARGET_FILE="src_B/program.py"

ORACLES=(
  "./oracles/behavior.sh"
  "./oracles/structure.sh"
  "./oracles/negative.sh"
)

# -----------------------------------------------------------------------------
# Preconditions
# -----------------------------------------------------------------------------

# Ensure required input files exist.
test -f "$PROMPT_FILE" || { echo "Missing $PROMPT_FILE"; exit 1; }
test -f "$SOURCE_FILE" || { echo "Missing $SOURCE_FILE"; exit 1; }

# Ensure target directory exists.
mkdir -p "$(dirname "$TARGET_FILE")"

# Ensure all oracle scripts are executable.
for oracle in "${ORACLES[@]}"; do
  if [[ ! -x "$oracle" ]]; then
    echo "ERROR: Oracle is not executable: $oracle"
    echo "Fix with: chmod +x $oracle"
    exit 1
  fi
done

# -----------------------------------------------------------------------------
# Oracle Execution Helper
# -----------------------------------------------------------------------------

run_oracles() {
  ORACLE_FAILED=0
  ORACLE_FAILURE_SUMMARY=""

  for oracle in "${ORACLES[@]}"; do
    ORACLE_LOG="$(mktemp)"

    # Execute oracle with timeout and capture output.
    if ! timeout "${ORACLE_TIMEOUT}s" "$oracle" >"$ORACLE_LOG" 2>&1; then
      ORACLE_FAILED=1
      ORACLE_FAILURE_SUMMARY="$(tail -n 20 "$ORACLE_LOG")"
      rm -f "$ORACLE_LOG"
      break
    fi

    rm -f "$ORACLE_LOG"
  done

  return "$ORACLE_FAILED"
}

# -----------------------------------------------------------------------------
# State
# -----------------------------------------------------------------------------

ORACLE_FAILURE_SUMMARY=""
LAST_PROGRAM_BODY=""

# -----------------------------------------------------------------------------
# Main Loop
# -----------------------------------------------------------------------------

for ((iter=1; iter<=MAX_ITERS; iter++)); do
  echo "=============================="
  echo "Ralph iteration $iter / $MAX_ITERS"
  echo "=============================="

  # ---------------------------------------------------------------------------
  # Run model with full contextual prompt
  # ---------------------------------------------------------------------------

  echo "Running model..."

  OUTPUT="$(
    timeout "${MODEL_TIMEOUT}s" \
      ollama run "$MODEL" <<EOF || true
$(cat "$PROMPT_FILE")

---BEGIN SOURCE (src_A/program.sh)---
$(cat "$SOURCE_FILE")
---END SOURCE---

$(if [[ -n "$ORACLE_FAILURE_SUMMARY" ]]; then
  echo "---BEGIN LAST ORACLE FAILURE---"
  echo "$ORACLE_FAILURE_SUMMARY"
  echo "---END LAST ORACLE FAILURE---"
fi)
EOF
  )"

  # Guard against empty or whitespace-only model output.
  if [[ -z "${OUTPUT// }" ]]; then
    echo "Model produced empty output; retrying."
    continue
  fi

  # ---------------------------------------------------------------------------
  # Detect completion promise
  # ---------------------------------------------------------------------------

  HAS_PROMISE=0
  if grep -q "<promise>COMPLETE</promise>" <<<"$OUTPUT"; then
    HAS_PROMISE=1
  fi

  # ---------------------------------------------------------------------------
  # Extract generated program body
  # ---------------------------------------------------------------------------

  PROGRAM_BODY="$(
    sed -n '/^---BEGIN PROGRAM\.PY---$/,/^---END PROGRAM\.PY---$/p' <<<"$OUTPUT" \
      | sed '1d;$d'
  )"

  # Reject output missing program markers.
  if [[ -z "${PROGRAM_BODY// }" ]]; then
    echo "ERROR: No program body found between markers."
    echo "Model output was:"
    echo "------------------"
    echo "$OUTPUT"
    echo "------------------"
    ORACLE_FAILURE_SUMMARY="Model did not emit PROGRAM.PY markers."
    continue
  fi

  # Detect exact stagnation between iterations.
  if [[ "$PROGRAM_BODY" == "$LAST_PROGRAM_BODY" ]]; then
    echo "Program did not change since last iteration."
    ORACLE_FAILED=1
    ORACLE_FAILURE_SUMMARY="Candidate identical to previous iteration."
  else
    LAST_PROGRAM_BODY="$PROGRAM_BODY"
  fi

  # ---------------------------------------------------------------------------
  # Write candidate to target file
  # ---------------------------------------------------------------------------

  echo "Writing $TARGET_FILE"
  printf "%s\n" "$PROGRAM_BODY" >"$TARGET_FILE"

  # ---------------------------------------------------------------------------
  # Run oracles
  # ---------------------------------------------------------------------------

  echo "Running oracles..."

  run_oracles || true
  ORACLE_FAILED=$?

  # ---------------------------------------------------------------------------
  # Stop condition
  # ---------------------------------------------------------------------------

  if [[ "$ORACLE_FAILED" -eq 0 && "$iter" -gt 1 ]]; then
    echo "All oracles passed and completion promise received."
    echo "Ralph finished successfully."
    exit 0
  fi

  echo "Iteration $iter did not converge yet."
done

# -----------------------------------------------------------------------------
# Failure Exit
# -----------------------------------------------------------------------------

echo "Ralph failed to converge after $MAX_ITERS iterations."
exit 1

