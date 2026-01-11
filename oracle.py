#!/usr/bin/env python3
# =============================================================================
# Project:      RalphTheArbiter
# Author:       Cédric P. Legendre
# Created:      2026-01-11
# File:         oracle.py
# Description:  Python wrappers for executable oracle scripts used by
#               RalphTheArbiter to evaluate candidate artifacts.
# Safe Summary: Provides isolated, deterministic oracle interfaces that
#               judge AI-generated candidates without trusting model intent.
# License:      MIT
# =============================================================================

"""
Oracle wrappers for RalphTheArbiter.

This module defines Python interfaces for invoking external oracle scripts.
Each oracle evaluates a candidate artifact independently and returns a Verdict
based solely on observable behavior or structural policy compliance.
"""

import subprocess

from arbiter import Verdict


class BehavioralOracle:
    """
    Behavioral equivalence oracle.

    This oracle delegates evaluation to an external script that determines
    whether a candidate preserves observable behavior relative to a reference
    implementation.
    """

    def __init__(self, script_path: str = "oracles/behavior.sh"):
        """
        Initialize the BehavioralOracle.

        Args:
            script_path (str): Path to the behavioral oracle script.
        """
        self.script_path = script_path

    def evaluate(self, candidate):
        """
        Evaluate a candidate using the behavioral oracle.

        Args:
            candidate: The candidate artifact to evaluate.

        Returns:
            Verdict: Result of the behavioral evaluation.
        """
        result = subprocess.run(
            [self.script_path],
            input=candidate.content,
            text=True,
            capture_output=True,
        )

        passed = result.returncode == 0

        return Verdict(
            passed=passed,
            signals={
                "stdout": result.stdout,
                "stderr": result.stderr,
                "returncode": result.returncode,
            },
            explanation=(
                "Behavioral oracle failed"
                if not passed
                else "Behavioral oracle passed"
            ),
        )


class NegativeOracle:
    """
    Forbidden-behavior oracle.

    This oracle checks for the presence of explicitly forbidden constructs
    or behaviors, independent of functional correctness.
    """

    def __init__(self, script_path: str = "oracles/negative.sh"):
        """
        Initialize the NegativeOracle.

        Args:
            script_path (str): Path to the negative oracle script.
        """
        self.script_path = script_path

    def evaluate(self, candidate):
        """
        Evaluate a candidate using the negative oracle.

        Args:
            candidate: The candidate artifact to evaluate.

        Returns:
            Verdict: Result of the negative evaluation.
        """
        result = subprocess.run(
            [self.script_path],
            input=candidate.content,
            text=True,
            capture_output=True,
        )

        passed = result.returncode == 0

        return Verdict(
            passed=passed,
            signals={
                "stdout": result.stdout,
                "stderr": result.stderr,
                "returncode": result.returncode,
            },
            explanation=(
                "Negative oracle failed"
                if not passed
                else "Negative oracle passed"
            ),
        )


class StructuralOracle:
    """
    Structural and idiomatic constraint oracle.

    This oracle enforces target-language structural rules and coding norms,
    reporting violations independently of behavioral correctness.
    """

    def __init__(self, script_path: str = "oracles/structure.sh"):
        """
        Initialize the StructuralOracle.

        Args:
            script_path (str): Path to the structural oracle script.
        """
        self.script_path = script_path

    def evaluate(self, candidate):
        """
        Evaluate a candidate using the structural oracle.

        Args:
            candidate: The candidate artifact to evaluate.

        Returns:
            Verdict: Result of the structural evaluation.
        """
        result = subprocess.run(
            [self.script_path],
            input=candidate.content,
            text=True,
            capture_output=True,
        )

        # Count reported violations or errors from oracle output.
        output = (result.stdout or "") + (result.stderr or "")
        violations = [
            line
            for line in output.splitlines()
            if "violation" in line.lower() or "error" in line.lower()
        ]

        passed = result.returncode == 0

        return Verdict(
            passed=passed,
            signals={
                "returncode": result.returncode,
                "violations": len(violations),
            },
            explanation=(
                f"Structural violations: {len(violations)}"
                if not passed
                else "Structural constraints satisfied"
            ),
        )

