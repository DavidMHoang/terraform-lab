output "bucket_name" {
  value = aws_s3_bucket.secure_bucket.bucket
}

output "bucket_arn" {
  value = aws_s3_bucket.secure_bucket.arn
}

output "cloudtrail_name" {
  description = "Name of the Terraform-managed CloudTrail trail"
  value       = aws_cloudtrail.s3_data_events.name
}

output "cloudtrail_log_bucket" {
  description = "Bucket receiving CloudTrail log files"
  value       = aws_s3_bucket.cloudtrail_logs.id
}

output "cloudtrail_log_group" {
  description = "CloudWatch log group receiving CloudTrail events"
  value       = aws_cloudwatch_log_group.cloudtrail.name
}

output "capstone_role_arn" {
  description = "ARN of the simulated compromised workload role"
  value       = aws_iam_role.capstone_reader.arn
}
