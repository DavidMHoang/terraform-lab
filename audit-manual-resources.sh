#!/usr/bin/env bash

# Inventory only. This script does not delete or modify anything.

REGIONS=("us-west-2" "us-east-1")

echo "=================================================="
echo "CURRENT AWS IDENTITY"
echo "=================================================="
aws sts get-caller-identity \
  --query '{Arn:Arn,Account:Account}' \
  --output table \
  --no-cli-pager

echo
echo "=================================================="
echo "S3 BUCKETS — GLOBAL"
echo "=================================================="
aws s3api list-buckets \
  --query 'Buckets[].[Name,CreationDate]' \
  --output table \
  --no-cli-pager

echo
echo "=================================================="
echo "CUSTOM IAM POLICIES — GLOBAL"
echo "=================================================="
aws iam list-policies \
  --scope Local \
  --query 'Policies[].[PolicyName,AttachmentCount,Arn]' \
  --output table \
  --no-cli-pager

echo
echo "=================================================="
echo "LAB-RELATED IAM ROLES — GLOBAL"
echo "=================================================="
aws iam list-roles \
  --query 'Roles[?contains(RoleName, `LogReader`) || contains(RoleName, `AdminRole`) || contains(RoleName, `terraform`) || contains(RoleName, `CloudTrail`)].[RoleName,CreateDate]' \
  --output table \
  --no-cli-pager

echo
echo "=================================================="
echo "IAM INSTANCE PROFILES — GLOBAL"
echo "=================================================="
aws iam list-instance-profiles \
  --query 'InstanceProfiles[].[InstanceProfileName,CreateDate]' \
  --output table \
  --no-cli-pager

for REGION in "${REGIONS[@]}"; do
  echo
  echo "##################################################"
  echo "REGION: $REGION"
  echo "##################################################"

  echo
  echo "---------------- EC2 INSTANCES ----------------"
  aws ec2 describe-instances \
    --region "$REGION" \
    --filters \
      "Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down" \
    --query 'Reservations[].Instances[].[InstanceId,State.Name,InstanceType,PublicIpAddress,PrivateIpAddress]' \
    --output table \
    --no-cli-pager

  echo
  echo "---------------- EBS VOLUMES ----------------"
  aws ec2 describe-volumes \
    --region "$REGION" \
    --query 'Volumes[].[VolumeId,State,Size,Encrypted,Attachments[0].InstanceId]' \
    --output table \
    --no-cli-pager

  echo
  echo "---------------- ELASTIC IP ADDRESSES ----------------"
  aws ec2 describe-addresses \
    --region "$REGION" \
    --query 'Addresses[].[AllocationId,PublicIp,AssociationId,InstanceId]' \
    --output table \
    --no-cli-pager

  echo
  echo "---------------- NAT GATEWAYS ----------------"
  aws ec2 describe-nat-gateways \
    --region "$REGION" \
    --query 'NatGateways[].[NatGatewayId,State,VpcId,SubnetId]' \
    --output table \
    --no-cli-pager

  echo
  echo "---------------- VPC ENDPOINTS ----------------"
  aws ec2 describe-vpc-endpoints \
    --region "$REGION" \
    --query 'VpcEndpoints[].[VpcEndpointId,VpcEndpointType,ServiceName,State,VpcId]' \
    --output table \
    --no-cli-pager

  echo
  echo "---------------- NON-DEFAULT VPCS ----------------"
  aws ec2 describe-vpcs \
    --region "$REGION" \
    --query 'Vpcs[?IsDefault==`false`].[VpcId,CidrBlock,State]' \
    --output table \
    --no-cli-pager

  echo
  echo "---------------- CLOUDTRAIL TRAILS ----------------"
  aws cloudtrail describe-trails \
    --region "$REGION" \
    --include-shadow-trails false \
    --query 'trailList[].[Name,HomeRegion,S3BucketName,CloudWatchLogsLogGroupArn,IsMultiRegionTrail]' \
    --output table \
    --no-cli-pager

  echo
  echo "---------------- CLOUDWATCH LOG GROUPS ----------------"
  aws logs describe-log-groups \
    --region "$REGION" \
    --query 'logGroups[].[logGroupName,storedBytes,retentionInDays]' \
    --output table \
    --no-cli-pager

  echo
  echo "---------------- CLOUDWATCH ALARMS ----------------"
  aws cloudwatch describe-alarms \
    --region "$REGION" \
    --query 'MetricAlarms[].[AlarmName,StateValue,Namespace,MetricName]' \
    --output table \
    --no-cli-pager

  echo
  echo "---------------- SNS TOPICS ----------------"
  aws sns list-topics \
    --region "$REGION" \
    --query 'Topics[].TopicArn' \
    --output table \
    --no-cli-pager

  echo
  echo "---------------- KMS ALIASES ----------------"
  aws kms list-aliases \
    --region "$REGION" \
    --query 'Aliases[?TargetKeyId!=null].[AliasName,TargetKeyId]' \
    --output table \
    --no-cli-pager
done