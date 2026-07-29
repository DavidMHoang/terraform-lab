# AWS Security Monitoring and Automation Lab

## Overview

This project provisions an AWS S3 security-monitoring lab with Terraform. It
demonstrates private, versioned S3 storage, prefix-scoped IAM access,
CloudTrail data-event logging, CloudWatch metric filters and alarms, and a
simulated compromised-role containment control.

The live environment was intentionally destroyed after validation to control
costs and test repeatable infrastructure teardown. This repository contains
sanitized source code only; it does not include credentials, Terraform state,
account identifiers, or generated AWS inventory reports.

## What I Built

- A private S3 bucket with versioning, ownership enforcement, encryption at
  rest, public-access blocking, lifecycle controls, and TLS enforcement
- Least-privilege IAM policies restricted to the `allowed/` object prefix
- A dedicated CloudTrail log bucket and CloudWatch Logs destination
- CloudTrail data-event collection scoped to S3 `GetObject` activity
- Burst and sustained-read CloudWatch alarms
- Role-specific detection for a simulated compromised workload
- An explicit-deny containment policy for the simulated role
- Read-only audit and cleanup-verification scripts
- A controlled script for deleting versioned lab buckets

## Architecture

```text
IAM reader role
      |
      v
S3 allowed/ prefix
      |
      v
CloudTrail data events
      |
      +--------------------+
      |                    |
      v                    v
CloudTrail S3 archive   CloudWatch Logs
                            |
                            v
                       Metric filters
                            |
                            v
                      CloudWatch alarms
```

## Why It Was Technically Difficult

The detection path crosses S3, IAM, CloudTrail, CloudWatch Logs, metric
filters, and alarms. Each service has its own resource policies and event
formats. The implementation required the CloudTrail delivery policy, source
ARN, log-delivery role, event selector, metric-filter pattern, and alarm
dimensions to agree across multiple Terraform files.

The incident-response exercise also required reasoning about IAM policy
evaluation. An explicit deny overrides an allow, so containment sequencing
must be tested separately from normal reader-role behavior.

## What Broke and What I Learned

Static validation alone does not prove that telemetry reaches the end of a
detection pipeline. Each stage must be tested independently: generate an S3
event, confirm CloudTrail recorded it, confirm CloudWatch received it, verify
the metric changed, and then observe the alarm state.

An AI-assisted review also identified that the containment policy is attached
unconditionally in the current lab configuration. That explicit deny blocks
the simulated role's allowed S3 reads. This is useful for demonstrating IAM
precedence, but a full exercise should test successful access before applying
containment.

## AI-Assisted Security Review

The [`ai-security-review/`](ai-security-review/) directory preserves an AI
review workflow for this Terraform configuration:

1. The review prompt records the scope and architecture context.
2. The raw findings preserve the AI's initial assessment.
3. The validation file cross-references each finding against source code and
   distinguishes confirmed issues, contextual risks, and false positives.
4. The lessons-learned file documents where AI helped and where human judgment
   remains necessary.

The source-based validation is complete, but the repository owner should
complete the human sign-off checklist before presenting the review as manually
validated.

## Repository Contents

- `main.tf`: S3 controls and the prefix-scoped reader policy
- `detection.tf`: CloudTrail, log delivery, metrics, and alarms
- `capstone.tf`: Simulated compromised role, detection, and containment
- `variables.tf`: Configurable project inputs
- `outputs.tf`: Selected Terraform outputs
- `terraform.tfvars.example`: Sanitized input example
- `audit-manual-resources.sh`: Read-only AWS resource inventory
- `verify-cleanup.sh`: Read-only post-destroy verification
- `delete-lab-buckets.sh`: Confirmed deletion of explicitly supplied buckets
- `ai-security-review/`: AI review artifacts and validation workflow

## Reproduction

### Prerequisites

- Terraform 1.x
- AWS CLI configured with credentials for a disposable lab account
- Permission to create the declared S3, IAM, CloudTrail, and CloudWatch
  resources

### Validate and Plan

```bash
cp terraform.tfvars.example terraform.tfvars
# Replace the placeholder values in terraform.tfvars.

terraform init
terraform fmt -check
terraform validate
terraform plan
```

Review every planned resource before running `terraform apply`. This lab uses
`force_destroy` for disposable S3 buckets and includes an explicit-deny
containment policy.

### Cleanup Verification

```bash
TERRAFORM_USER="your-lab-user" ./verify-cleanup.sh
```

The audit scripts can print sensitive account metadata. Do not redirect their
raw output into files that will be committed.

## Security Notice

Do not commit Terraform state, credentials, private keys, account identifiers,
real variable files, or generated cloud inventory. The included `.gitignore`
excludes common local Terraform artifacts and generated audit reports.
