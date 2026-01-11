#!/usr/bin/env python3
# =============================================================================
# Project:      RalphTheArbiter
# Author:       Cédric P. Legendre
# Created:      2026-01-11
# File:         arbiter.py
# Description:  Core arbitration logic for the RalphTheArbiter framework.
#               Aggregates oracle verdicts to enforce judge-first convergence.
# Safe Summary: Determines whether AI-generated candidates are accepted, rejected,
#               or require further refinement under explicit external constraints.
# License:      MIT
# =============================================================================

"""
Arbitration core for RalphTheArbiter.

This module defines the data structures and logic used to adjudicate
AI-generated candidates under explicit oracle-based constraints.
Acceptance is based on convergence rules rather than model intent.
"""


def normalize_signals(signals: dict) -> dict:
    """
    Normalize oracle signals to retain only stable, meaningful indicators.

    This function removes noisy or non-deterministic data from oracle signals
    to allow reliable comparison between iterations.

    Args:
        signals (dict): Raw signals returned by oracle evaluations.

    Returns:
        dict: Normalized signals containing only stable comparison keys.
    """
    normalized = {}

    for oracle_name, data in signals.items():
        # Retain only stable keys relevant for progress comparison.
        if isinstance(data, dict):
            normalized[oracle_name] = {
                key: value
                for key, value in data.items()
                if key in ("returncode", "violations")
            }
        else:
            normalized[oracle_name] = data

    return normalized


class Verdict:
    """
    Represents the outcome of an arbitration decision.

    Attributes:
        passed (bool): Whether the candidate is accepted.
        signals (dict): Oracle signals associated with the decision.
        explanation (str): Human-readable explanation of the verdict.
    """

    def __init__(self, passed: bool, signals=None, explanation: str = ""):
        """
        Initialize a Verdict.

        Args:
            passed (bool): Acceptance status.
            signals (dict, optional): Oracle signals. Defaults to empty dict.
            explanation (str, optional): Explanation of the decision.
        """
        self.passed = passed
        self.signals = signals or {}
        self.explanation = explanation


class Candidate:
    """
    Represents a candidate artifact submitted for arbitration.

    Attributes:
        content (str): Candidate content (e.g., generated code).
        iteration (int): Iteration number in the convergence loop.
    """

    def __init__(self, content: str, iteration: int):
        """
        Initialize a Candidate.

        Args:
            content (str): Candidate content.
            iteration (int): Iteration index.
        """
        self.content = content
        self.iteration = iteration


class Arbiter:
    """
    Aggregates oracle verdicts to determine candidate acceptance.

    The Arbiter enforces convergence rules such as mandatory refinement,
    stagnation rejection, and measurable progress requirements.
    """

    def __init__(self, oracles):
        """
        Initialize the Arbiter.

        Args:
            oracles (list): A list of oracle instances providing evaluations.
        """
        self.oracles = oracles
        self.last_content = None
        self.last_signals = None

    def adjudicate(self, candidate: Candidate) -> Verdict:
        """
        Adjudicate a candidate using all registered oracles.

        Applies convergence rules in the following order:
        1. Reject initial candidate unconditionally.
        2. Reject exact stagnation.
        3. Reject oracle failures.
        4. Reject lack of measurable progress.
        5. Accept only if all constraints are satisfied.

        Args:
            candidate (Candidate): The candidate to adjudicate.

        Returns:
            Verdict: The resulting arbitration verdict.
        """
        # Rule 1: Never accept the first iteration.
        if candidate.iteration == 1:
            self.last_content = candidate.content
            return Verdict(
                passed=False,
                signals={"bootstrap": True},
                explanation=(
                    "Initial candidate requires at least one refinement cycle."
                ),
            )

        # Rule 2: Reject exact stagnation.
        if self.last_content == candidate.content:
            return Verdict(
                passed=False,
                signals={"stagnation": True},
                explanation=(
                    "Candidate identical to previous iteration. "
                    "You must change the implementation in response to oracle feedback. "
                    "Repeated identical submissions will not be accepted."
                ),
            )

        all_signals = {}
        explanations = []

        for oracle in self.oracles:
            verdict = oracle.evaluate(candidate)
            all_signals[type(oracle).__name__] = verdict.signals
            explanations.append(verdict.explanation)

            # Immediate rejection on oracle failure.
            if not verdict.passed:
                self.last_content = candidate.content
                self.last_signals = normalize_signals(all_signals)
                return Verdict(
                    passed=False,
                    signals=all_signals,
                    explanation="\n".join(explanations),
                )

        # Rule 3: Require measurable progress in normalized oracle signals.
        if self.last_signals == normalize_signals(all_signals):
            return Verdict(
                passed=False,
                signals=all_signals,
                explanation="No measurable improvement over previous iteration.",
            )

        # Update state on successful convergence.
        self.last_content = candidate.content
        self.last_signals = all_signals

        return Verdict(
            passed=True,
            signals=all_signals,
            explanation="All oracles passed with measurable progress.",
        )

