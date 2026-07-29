# Validated Findings

## Validation Method

Each AI claim was cross-referenced against the sanitized Terraform and shell
source. Findings that depend on production requirements or external AWS
controls were not automatically accepted as defects.

This is a second-pass source validation performed with AI assistance. It is
not a substitute for the repository owner's manual review or runtime testing.

## Results

| ID      | Source-validation result            | Disposition                                                |
| ------- | ----------------------------------- | ---------------------------------------------------------- |
| SEC-001 | Confirmed                           | Actionable script-safety risk                              |
| SEC-002 | Confirmed in repository             | Actionable unless external alarm routing exists            |
| SEC-003 | Confirmed                           | Functional conflict requiring exercise sequencing          |
| SEC-004 | Confirmed                           | Scope limitation; document or expand based on threat model |
| SEC-005 | Confirmed                           | Intentional lab risk; unacceptable for durable evidence    |
| SEC-006 | Technically accurate but contextual | Optional hardening, not a vulnerability by itself          |
| SEC-007 | Confirmed                           | Low-severity local metadata risk                           |

## Validation Notes

### SEC-001: Confirmed

`delete-lab-buckets.sh` accepts arbitrary positional bucket names, uses one
`DELETE` confirmation, removes every object version, and then deletes each
bucket. No account, tag, or naming validation is present. The finding is valid
even though the script is intentionally destructive.

### SEC-002: Confirmed in the repository

None of the three `aws_cloudwatch_metric_alarm` resources defines
`alarm_actions`, and no SNS or EventBridge response target is declared. The
repository therefore detects alarm state changes without demonstrating human
notification. An external integration could reduce the runtime risk but is not
evidenced here.

### SEC-003: Confirmed

The capstone role receives `s3:GetObject` under `allowed/`, while its inline
containment policy explicitly denies `s3:*` for the bucket. AWS explicit-deny
precedence means normal successful reader behavior cannot be tested while the
containment policy is attached. This is the most important cross-file logic
finding.

### SEC-004: Confirmed

The advanced event selector is explicitly limited to `GetObject` events under
`allowed/`, and the trail is single-region. This is valid for a focused lab,
but the metric and alarm documentation must not imply account-wide S3
monitoring.

### SEC-005: Confirmed, with lab context

Both S3 buckets use `force_destroy = true`, and CloudWatch retention is seven
days. This supports low-cost teardown but weakens evidence preservation. The
risk is accepted only because the repository describes an ephemeral lab.

### SEC-006: Reclassified as optional hardening

The AI correctly observed that the repository uses SSE-S3 rather than a
customer-managed KMS key. SSE-S3 still provides encryption at rest. Without a
stated key-separation or compliance requirement, the absence of a
customer-managed key is not a vulnerability. This is retained as a production
hardening option and demonstrates why AI severity requires human context.

### SEC-007: Confirmed

Temporary files are deleted during normal execution, but the script does not
register an exit trap. A failure after `mktemp` can leave object-key and
version-ID metadata behind.

## Human Sign-Off Checklist

The repository owner should complete these checks before describing the
findings as manually validated:

- [x] Read each cited Terraform and shell section directly.
- [x] Confirm that the repository's intended detection scope is only
      `allowed/` S3 reads.
- [x] Decide whether containment should be disabled by default. Decision:
      disable it before a future end-to-end deployment; the current behavior
      remains documented as a known limitation.
- [x] Decide whether alarm notification is required for the demonstration.
      Decision: external notification is future work and is not claimed by the
      current repository.
- [x] Confirm that `force_destroy` and seven-day retention are acceptable only
      for this disposable lab.
- [ ] Run a plan in a disposable AWS account and inspect all resource changes.
- [ ] Generate a test read and verify CloudTrail, metric, and alarm behavior.
- [x] Record reviewer name, date, and final accepted findings below.

**Human reviewer:** David M. Hoang  
**Review date:** 2026-07-29  
**Final disposition:** Static review approved for publication.

- SEC-001, SEC-002, SEC-003, and SEC-007 remain documented remediation items.
- SEC-004 and SEC-005 are accepted as lab-scoped limitations SEC-006 is optional hardening. Runtime validation remains pending.
