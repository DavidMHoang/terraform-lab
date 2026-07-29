# Lessons Learned

## What the AI Did Well

- Traced the detection path across Terraform files instead of treating each
  resource independently.
- Identified the conflict between the role's allow policy and the always-on
  containment deny.
- Noticed that CloudWatch alarms existed without a demonstrated notification
  path.
- Distinguished destructive lab settings from controls appropriate for
  durable audit evidence.
- Found a shell cleanup edge case that was separate from AWS configuration.

## Where the AI Needed Context

The first-pass review treated customer-managed KMS encryption as a security
finding. The code already enables SSE-S3, so this is not a vulnerability unless
the project requires customer-controlled key policies or compliance-specific
separation. Architecture intent changed the disposition.

The AI also could not determine whether account-level alarm routing, an
organization trail, or other controls existed outside the repository. Those
claims remain bounded to what the source demonstrates.

## What Made the Review Difficult

The effective behavior was distributed across S3 policies, IAM roles,
CloudTrail selectors, CloudWatch filters, alarms, and a containment policy.
Reviewing one file at a time would miss important relationships, particularly
explicit-deny precedence and the difference between collected events and alarm
notifications.

## Process Improvements

- Supply architecture intent before asking for severity ratings.
- Require exact source references and explicit assumptions.
- Separate confirmed defects from optional hardening.
- Preserve raw AI output before validation so corrections are auditable.
- Validate static findings with `terraform validate`, policy simulation, and
  an end-to-end telemetry test.
- Require a human reviewer to sign off rather than asking a second AI pass to
  serve as manual validation.

## Practical Takeaway

AI accelerated broad review and cross-file hypothesis generation, but it did
not replace threat-model decisions or runtime evidence. The most credible
workflow is AI-assisted discovery followed by source validation, deployment
testing, and documented human judgment.
