# Initial AI-Generated Findings

> This file preserves the first-pass AI assessment. These findings are not
> accepted until they are checked in `validated-findings.md`.

## Scope and Assumptions

The review covered the Terraform configuration and three shell scripts. It
assumed a disposable, single-account lab. Deployment state, effective AWS
permissions, organization controls, runtime telemetry, and integrations
outside this repository were unavailable.

## Findings

### SEC-001: Destructive bucket script lacks scope guardrails

**Severity:** High  
**Location:** `delete-lab-buckets.sh:6-14`, `delete-lab-buckets.sh:23-110`

The script accepts arbitrary bucket names and permanently deletes current
objects, historical versions, delete markers, and each bucket after one global
confirmation. It does not validate the caller account, bucket tags, or a lab
naming rule.

**Recommendation:** Verify the account and lab tags before deletion and use
per-bucket confirmation or an explicit allowlist.

### SEC-002: Alarms have no notification or response actions

**Severity:** Medium  
**Location:** `detection.tf:299-343`, `capstone.tf:108-128`

The alarms do not define `alarm_actions` or another response integration, and
no SNS resource is declared.

**Recommendation:** Connect alarms to a monitored notification or controlled
response target, unless an external account-level integration is verified.

### SEC-003: Containment is permanently attached to the reader role

**Severity:** Medium  
**Location:** `capstone.tf:43-89`, `capstone.tf:130-153`

The role receives an allow policy for `allowed/` and an unconditional explicit
deny for all S3 actions against the same bucket. The deny wins during every
deployment.

**Recommendation:** Make containment a separate exercise phase and test
successful reads before applying it.

### SEC-004: Detection scope is narrower than names imply

**Severity:** Medium  
**Location:** `detection.tf:227-270`, `detection.tf:282-343`

The single-region trail records only `GetObject` data events under one bucket's
`allowed/` prefix. The resulting metrics do not cover other prefixes, buckets,
list operations, writes, deletes, or management events.

**Recommendation:** Document the narrow threat model, use more precise names,
or expand event coverage.

### SEC-005: Terraform destruction can remove data and audit evidence

**Severity:** Medium  
**Location:** `main.tf:14-16`, `detection.tf:28-33`, `detection.tf:171-174`

Both buckets can be force-destroyed, and CloudWatch retains logs for seven
days. No immutable archive is declared.

**Recommendation:** Disable force deletion and increase or isolate retention
outside disposable labs.

### SEC-006: Audit storage does not use customer-managed KMS keys

**Severity:** Low  
**Location:** `main.tf:119-127`, `detection.tf:67-75`,
`detection.tf:171-179`

The buckets use SSE-S3 (`AES256`), and the log group has no customer-managed
KMS key.

**Recommendation:** Consider customer-managed KMS keys where independent key
policy control or compliance requirements justify them.

### SEC-007: Temporary object inventories may survive script failure

**Severity:** Low  
**Location:** `delete-lab-buckets.sh:48-105`

Temporary files are removed on normal paths but have no exit trap. A failed AWS
or Python command could leave object keys and version IDs in the temporary
directory.

**Recommendation:** Register a cleanup trap immediately after temporary files
are created.

## Positive Controls

- Public S3 access is comprehensively blocked.
- ACL ambiguity is removed with `BucketOwnerEnforced`.
- Both buckets use encryption and versioning.
- Bucket policies deny non-TLS access.
- IAM read permissions are restricted to the `allowed/` prefix.
- CloudTrail delivery is constrained by source ARN.
- CloudTrail log-file validation is enabled.
- Log-delivery permissions are scoped to the declared log group.
- Both general and role-specific detections are defined.

## Initial Review Limitations

No deployment, Terraform plan, AWS API query, policy simulation, event
generation, alarm test, or external-control review was performed.
