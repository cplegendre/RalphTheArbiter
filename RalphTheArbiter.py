#!/usr/bin/env python3
# =============================================================================
# Project:      RalphTheArbiter
# Author:       Cédric P. Legendre
# Created:      2026-01-11
# File:         RalphTheArbiter.py
# Description:  Main execution entrypoint for running the RalphTheArbiter
#               convergence loop using an LLM generator and external oracles.
# Safe Summary: Coordinates candidate generation, arbitration, and iteration
#               until oracle-verified convergence or bounded failure.
# License:      MIT
# =============================================================================

"""
RalphTheArbiter execution entrypoint.

This module orchestrates the interaction between a generator model,
the arbitration logic, and external oracles to enforce judge-first
convergence of AI-generated artifacts.
"""

import subprocess
from typing import Optional

from arbiter import Arbiter, Candidate
from oracle import BehavioralOracle, NegativeOracle, StructuralOracle


MODEL = "llama3:8b"
MAX_ITERS = 50

PROMPT_FILE = "PROMPT.md"
SOURCE_FILE = "src_A/program.sh"
TARGET_FILE = "src_B/program.py"


def print_status(
    iteration: int,
    max_iters: int,
    accepted: bool,
    message: str,
) -> None:
    """
    Print a standardized iteration status line.

    Args:
        iteration (int): Current iteration number.
        max_iters (int): Maximum allowed iterations.
        accepted (bool): Whether the candidate was accepted.
        message (str): Explanation associated with the verdict.
    """
    prefix = "✅ Accepted" if accepted else "❌ Rejected"
    print(f"[{iteration:02d} / {max_iters}]")
    print(f"{prefix} — {message}")


def run_model(prompt: str) -> str:
    """
    Invoke the generator model with the given prompt.

    Args:
        prompt (str): Full prompt text provided to the model.

    Returns:
        str: Raw stdout produced by the model.
    """
    result = subprocess.run(
        ["ollama", "run", MODEL],
        input=prompt,
        text=True,
        capture_output=True,
    )
    return result.stdout.strip()


def extract_program(output: str) -> Optional[str]:
    """
    Extract the generated Python program from model output.

    The program must be enclosed between explicit BEGIN/END markers.

    Args:
        output (str): Raw model output.

    Returns:
        Optional[str]: Extracted program body if present, otherwise None.
    """
    begin_marker = "---BEGIN PROGRAM.PY---"
    end_marker = "---END PROGRAM.PY---"

    if begin_marker not in output or end_marker not in output:
        return None

    return output.split(begin_marker)[1].split(end_marker)[0].strip()


def main() -> None:
    """
    Execute the RalphTheArbiter convergence loop.

    Repeatedly invokes the generator model, extracts candidate artifacts,
    evaluates them with independent oracles, and terminates upon
    acceptance or exhaustion of the iteration budget.
    """
    arbiter = Arbiter(
        oracles=[
            BehavioralOracle(),
            StructuralOracle(),
            NegativeOracle(),
        ]
    )

    last_candidate: Optional[Candidate] = None

    for iteration in range(1, MAX_ITERS + 1):
        # Load generator prompt and reference source.
        with open(PROMPT_FILE, encoding="utf-8") as prompt_file:
            prompt = prompt_file.read()

        with open(SOURCE_FILE, encoding="utf-8") as source_file:
            source = source_file.read()

        model_input = f"""{prompt}

---BEGIN SOURCE---
{source}
---END SOURCE---
"""

        # Provide previous candidate context if available.
        if last_candidate is not None:
            model_input += f"""
---BEGIN LAST CANDIDATE---
{last_candidate.content}
---END LAST CANDIDATE---
"""

        output = run_model(model_input)
        program = extract_program(output)

        if not program:
            print_status(
                iteration,
                MAX_ITERS,
                False,
                "No program extracted from model output.",
            )
            continue

        # Write candidate artifact to target location.
        with open(TARGET_FILE, "w", encoding="utf-8") as target_file:
            target_file.write(program)

        candidate = Candidate(content=program, iteration=iteration)
        verdict = arbiter.adjudicate(candidate)

        if verdict.passed:
            print_status(iteration, MAX_ITERS, True, verdict.explanation)
            return

        print_status(iteration, MAX_ITERS, False, verdict.explanation)
        last_candidate = candidate

    print("❌ Ralph failed to converge.")


if __name__ == "__main__":
    main()

