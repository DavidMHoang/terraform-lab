#!/usr/bin/env bash

# Read-only AWS lab cleanup verification.
# This script does not create, modify, or delete resources.

set -u
export AWS_PAGER=""

REGIONS=("us-west-2" "us-east-1")
: "${TERRAFORM_USER:?Set TERRAFORM_USER to the IAM user name to audit}"

heading() {
  echo
  echo "=================================================="
  echo "$1"
  echo "=================================================="
}

count_lines() {
  sed '/^[[:space:]]*$/d' | wc -l | tr -d ' '
}

heading "TERRAFORM STATE"

TF_RESOURCES="$(terraform state list 2>/dev/null || true)"
TF_COUNT="$(printf '%s\n' "$TF_RESOURCES" | count_lines)"

echo "Terraform-managed resources remaining: $TF_COUNT"

if [[ "$TF_COUNT" -gt 0 ]]; then
  printf '%s\n' "$TF_RESOURCES"
else
  echo "PASS: Terraform state is empty."
fi

heading "CLOUDTRAIL TRAILS"

TRAIL_COUNT="$(
  aws cloudtrail list-trails \
    --region us-west-2 \
    --query 'length(Trails)' \
    --output text
)"

echo "Trails remaining: $TRAIL_COUNT"

aws cloudtrail list-trails \
  --region us-west-2 \
  --query 'Trails[].[Name,HomeRegion]' \
  --output table

heading "S3 BUCKETS — EXPECTED TO REMAIN FOR NOW"

BUCKET_COUNT="$(
  aws s3api list-buckets \
    --query 'length(Buckets)' \
    --output text
)"

echo "Buckets remaining: $BUCKET_COUNT"

aws s3api list-buckets \
  --query 'Buckets[].Name' \
  --output table

heading "CUSTOM IAM POLICIES"

POLICY_COUNT="$(
  aws iam list-policies \
    --scope Local \
    --query 'length(Policies)' \
    --output text
)"

echo "Customer-managed policies remaining: $POLICY_COUNT"

aws iam list-policies \
  --scope Local \
  --query 'Policies[].[PolicyName,AttachmentCount]' \
  --output table

heading "NON-SERVICE-LINKED IAM ROLES"

aws iam list-roles \
  --query 'Roles[?Path != `/aws-service-role/`].[RoleName,Path]' \
  --output table

heading "IAM INSTANCE PROFILES"

PROFILE_COUNT="$(
  aws iam list-instance-profiles \
    --query 'length(InstanceProfiles)' \
    --output text
)"

echo "Instance profiles remaining: $PROFILE_COUNT"

aws iam list-instance-profiles \
  --query 'InstanceProfiles[].InstanceProfileName' \
  --output table

heading "TERRAFORM USER — EXPECTED TO REMAIN FOR NOW"

echo "Attached policies:"

aws iam list-attached-user-policies \
  --user-name "$TERRAFORM_USER" \
  --query 'AttachedPolicies[].PolicyName' \
  --output table

echo "Inline policies:"

aws iam list-user-policies \
  --user-name "$TERRAFORM_USER" \
  --query 'PolicyNames' \
  --output table

ACTIVE_KEYS="$(
  aws iam list-access-keys \
    --user-name "$TERRAFORM_USER" \
    --query 'length(AccessKeyMetadata[?Status==`Active`])' \
    --output text
)"

echo "Active access keys: $ACTIVE_KEYS"

for REGION in "${REGIONS[@]}"; do
  heading "REGIONAL RESOURCES — $REGION"

  EC2_COUNT="$(
    aws ec2 describe-instances \
      --region "$REGION" \
      --filters \
        "Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down" \
      --query 'length(Reservations[].Instances[])' \
      --output text
  )"

  VOLUME_COUNT="$(
    aws ec2 describe-volumes \
      --region "$REGION" \
      --query 'length(Volumes)' \
      --output text
  )"

  EIP_COUNT="$(
    aws ec2 describe-addresses \
      --region "$REGION" \
      --query 'length(Addresses)' \
      --output text
  )"

  NAT_COUNT="$(
    aws ec2 describe-nat-gateways \
      --region "$REGION" \
      --query 'length(NatGateways[?State != `deleted`])' \
      --output text
  )"

  ENDPOINT_COUNT="$(
    aws ec2 describe-vpc-endpoints \
      --region "$REGION" \
      --query 'length(VpcEndpoints)' \
      --output text
  )"

  VPC_COUNT="$(
    aws ec2 describe-vpcs \
      --region "$REGION" \
      --query 'length(Vpcs[?IsDefault==`false`])' \
      --output text
  )"

  LOG_GROUP_COUNT="$(
    aws logs describe-log-groups \
      --region "$REGION" \
      --query 'length(logGroups)' \
      --output text
  )"

  ALARM_COUNT="$(
    aws cloudwatch describe-alarms \
      --region "$REGION" \
      --query 'length(MetricAlarms)' \
      --output text
  )"

  SNS_COUNT="$(
    aws sns list-topics \
      --region "$REGION" \
      --query 'length(Topics)' \
      --output text
  )"

  echo "EC2 instances:        $EC2_COUNT"
  echo "EBS volumes:          $VOLUME_COUNT"
  echo "Elastic IPs:          $EIP_COUNT"
  echo "NAT gateways:         $NAT_COUNT"
  echo "VPC endpoints:        $ENDPOINT_COUNT"
  echo "Non-default VPCs:     $VPC_COUNT"
  echo "CloudWatch log groups:$LOG_GROUP_COUNT"
  echo "CloudWatch alarms:    $ALARM_COUNT"
  echo "SNS topics:           $SNS_COUNT"

  echo
  echo "CloudWatch log groups still present:"

  aws logs describe-log-groups \
    --region "$REGION" \
    --query 'logGroups[].logGroupName' \
    --output table

  echo "CloudWatch alarms still present:"

  aws cloudwatch describe-alarms \
    --region "$REGION" \
    --query 'MetricAlarms[].AlarmName' \
    --output table

  echo "SNS topic names still present:"

  aws sns list-topics \
    --region "$REGION" \
    --query 'Topics[].TopicArn' \
    --output text |
    tr '\t' '\n' |
    awk -F: 'NF {print $NF}'

  echo
  echo "Customer-managed KMS aliases — expected to remain for now:"

  aws kms list-aliases \
    --region "$REGION" \
    --query 'Aliases[?TargetKeyId!=null && !starts_with(AliasName, `alias/aws/`)].AliasName' \
    --output table
done

heading "VERIFICATION COMPLETE"

echo "This report is read-only."
echo "Review every nonzero count before final credential cleanup."
