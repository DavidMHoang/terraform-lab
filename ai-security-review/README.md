# AI-Assisted Terraform Security Review

## Purpose

This directory documents a repeatable workflow for using an AI coding
assistant to review Terraform security controls without treating AI output as
ground truth.

## Workflow

1. Provide the sanitized Terraform files and architecture context to the AI.
2. Save the initial response without silently correcting it.
3. Validate every claim against exact source locations and AWS behavior.
4. Classify findings as confirmed, contextual, or rejected.
5. Record limitations and obtain human sign-off before remediation.

## Artifacts

- [`review-prompt.md`](review-prompt.md): Reproducible review instructions
- [`ai-generated-findings.md`](ai-generated-findings.md): Initial AI output
- [`validated-findings.md`](validated-findings.md): Source validation and
  human sign-off checklist
- [`lessons-learned.md`](lessons-learned.md): Review limitations and takeaways

## Review Boundary

The review is static and source-based. It does not prove that resources were
deployed, that events reached CloudWatch, or that an alarm notified a human.
Runtime tests, AWS IAM policy simulation, and account-level control review are
separate validation steps.
