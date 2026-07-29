data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

locals {
  trail_name = "terraform-s3-data-events"

  trail_arn = join(":", [
    "arn",
    data.aws_partition.current.partition,
    "cloudtrail",
    var.aws_region,
    data.aws_caller_identity.current.account_id,
    "trail/${local.trail_name}"
  ])

  cloudtrail_bucket_name = join("-", [
    "tf-cloudtrail",
    data.aws_caller_identity.current.account_id,
    var.aws_region
  ])
}

# --------------------------------------------------
# CloudTrail log bucket
# --------------------------------------------------

resource "aws_s3_bucket" "cloudtrail_logs" {
  bucket = local.cloudtrail_bucket_name

  # Lab-only setting so Terraform can delete a bucket
  # containing delivered CloudTrail logs.
  force_destroy = true

  tags = {
    Name        = "cloudtrail-audit-logs"
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_s3_bucket_versioning" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# --------------------------------------------------
# CloudTrail log-bucket policy
# --------------------------------------------------

data "aws_iam_policy_document" "cloudtrail_bucket" {
  statement {
    sid    = "DenyInsecureTransport"
    effect = "Deny"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = ["s3:*"]

    resources = [
      aws_s3_bucket.cloudtrail_logs.arn,
      "${aws_s3_bucket.cloudtrail_logs.arn}/*"
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }

    condition {
      test     = "Bool"
      variable = "aws:PrincipalIsAWSService"
      values   = ["false"]
    }
  }

  statement {
    sid    = "AWSCloudTrailAclCheck"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    actions = ["s3:GetBucketAcl"]

    resources = [
      aws_s3_bucket.cloudtrail_logs.arn
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }

  statement {
    sid    = "AWSCloudTrailWrite"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    actions = ["s3:PutObject"]

    resources = [
      "${aws_s3_bucket.cloudtrail_logs.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }
}

resource "aws_s3_bucket_policy" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id
  policy = data.aws_iam_policy_document.cloudtrail_bucket.json
}

# --------------------------------------------------
# CloudWatch Logs destination
# --------------------------------------------------

resource "aws_cloudwatch_log_group" "cloudtrail" {
  name              = "/aws/cloudtrail/terraform-s3-data-events"
  retention_in_days = 7

  tags = {
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_iam_role" "cloudtrail_to_cloudwatch" {
  name = "terraform-cloudtrail-cloudwatch-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Principal = {
          Service = "cloudtrail.amazonaws.com"
        }

        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy" "cloudtrail_to_cloudwatch" {
  name = "terraform-cloudtrail-cloudwatch-policy"
  role = aws_iam_role.cloudtrail_to_cloudwatch.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]

        Resource = "${aws_cloudwatch_log_group.cloudtrail.arn}:*"
      }
    ]
  })
}

# --------------------------------------------------
# CloudTrail data-event logging
# --------------------------------------------------

resource "aws_cloudtrail" "s3_data_events" {
  depends_on = [
    aws_s3_bucket_policy.cloudtrail_logs,
    aws_s3_bucket_public_access_block.cloudtrail_logs,
    aws_s3_bucket_ownership_controls.cloudtrail_logs,
    aws_s3_bucket_server_side_encryption_configuration.cloudtrail_logs,
    aws_iam_role_policy.cloudtrail_to_cloudwatch
  ]

  name                          = local.trail_name
  s3_bucket_name                = aws_s3_bucket.cloudtrail_logs.id
  include_global_service_events = false
  is_multi_region_trail         = false
  enable_log_file_validation    = true

  cloud_watch_logs_group_arn = "${aws_cloudwatch_log_group.cloudtrail.arn}:*"
  cloud_watch_logs_role_arn  = aws_iam_role.cloudtrail_to_cloudwatch.arn

  advanced_event_selector {
    name = "Log GetObject for the allowed prefix"

    field_selector {
      field  = "eventCategory"
      equals = ["Data"]
    }

    field_selector {
      field  = "resources.type"
      equals = ["AWS::S3::Object"]
    }

    field_selector {
      field = "resources.ARN"

      starts_with = [
        "${aws_s3_bucket.secure_bucket.arn}/allowed/"
      ]
    }

    field_selector {
      field  = "eventName"
      equals = ["GetObject"]
    }
  }

  tags = {
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

# --------------------------------------------------
# Detection metric
# --------------------------------------------------

resource "aws_cloudwatch_log_metric_filter" "s3_get_object" {
  name           = "terraform-s3-getobject-count"
  log_group_name = aws_cloudwatch_log_group.cloudtrail.name

  pattern = "{ ($.eventSource = \"s3.amazonaws.com\") && ($.eventName = \"GetObject\") }"

  metric_transformation {
    name      = "S3GetObjectCount"
    namespace = "Security/Terraform"
    value     = "1"
  }
}

# --------------------------------------------------
# Burst alarm
# --------------------------------------------------

resource "aws_cloudwatch_metric_alarm" "s3_get_object_burst" {
  alarm_name        = "terraform-s3-getobject-burst"
  alarm_description = "Detects more than five S3 GetObject events in one minute"

  namespace   = "Security/Terraform"
  metric_name = "S3GetObjectCount"
  statistic   = "Sum"
  period      = 60

  comparison_operator = "GreaterThanThreshold"
  threshold           = 5
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  treat_missing_data  = "notBreaching"

  tags = {
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

# --------------------------------------------------
# Sustained alarm
# --------------------------------------------------

resource "aws_cloudwatch_metric_alarm" "s3_get_object_sustained" {
  alarm_name        = "terraform-s3-getobject-sustained"
  alarm_description = "Detects sustained S3 GetObject activity across fifteen minutes"

  namespace   = "Security/Terraform"
  metric_name = "S3GetObjectCount"
  statistic   = "Sum"
  period      = 300

  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 25
  evaluation_periods  = 3
  datapoints_to_alarm = 3
  treat_missing_data  = "notBreaching"

  tags = {
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}
