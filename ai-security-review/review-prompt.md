# Terraform Security Review Prompt

## Context Supplied to the AI

This is a disposable AWS security lab, not a production environment. It is
intended to demonstrate:

- A hardened, versioned S3 bucket
- Read access restricted to the `allowed/` prefix
- CloudTrail data events for S3 `GetObject`
- Delivery to an S3 audit bucket and CloudWatch Logs
- Burst, sustained, and role-specific CloudWatch alarms
- A simulated compromised role and an explicit-deny containment policy
- Repeatable teardown and cleanup verification

The repository does not provision active VPC, EC2, KMS, SNS, or VPC Flow Logs
resources. Account-level controls outside Terraform are unknown.

## Prompt

```text
Perform a static, read-only security review of main.tf, detection.tf,
capstone.tf, variables.tf, outputs.tf, and the shell scripts in this
repository.

For each finding, provide:
- A stable finding ID
- Severity
- Exact file and line references
- Evidence from the code
- Security or operational impact
- A concrete recommendation
- Any assumption that requires runtime or account-level validation

Reason across resource relationships rather than reviewing each file in
isolation. Check IAM trust and permissions, S3 controls, CloudTrail delivery
and event scope, CloudWatch metric and alarm behavior, containment sequencing,
retention, destructive operations, and shell-script safety.

Do not report the intentional absence of state, credentials, or real tfvars as
a defect. Do not assume that KMS, SNS, VPC, EC2, or external account controls
exist. Separate confirmed defects from optional production hardening. Include
positive controls and limitations. Do not modify files.
```

## Review Metadata

- Review type: AI-assisted static analysis
- Execution date: 2026-07-29
- Input: Sanitized local repository
- State and credentials supplied: No
