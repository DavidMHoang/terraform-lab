locals {
  terraform_user_arn = join("", [
    "arn:",
    data.aws_partition.current.partition,
    ":iam::",
    data.aws_caller_identity.current.account_id,
    ":user/",
    var.terraform_user_name
  ])
}

# --------------------------------------------------
# Simulated compromised workload role
# --------------------------------------------------

resource "aws_iam_role" "capstone_reader" {
  name = "terraform-capstone-reader-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "AllowTerraformUserToAssumeRole"
        Effect = "Allow"

        Principal = {
          AWS = local.terraform_user_arn
        }

        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Environment = var.environment
    Purpose     = "security-capstone"
    ManagedBy   = "terraform"
  }
}

resource "aws_iam_policy" "capstone_reader" {
  name        = "terraform-capstone-reader-policy"
  description = "Read-only access to the capstone S3 prefix"

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "ListAllowedPrefix"
        Effect = "Allow"

        Action = [
          "s3:ListBucket"
        ]

        Resource = aws_s3_bucket.secure_bucket.arn

        Condition = {
          StringLike = {
            "s3:prefix" = [
              "allowed",
              "allowed/*"
            ]
          }
        }
      },
      {
        Sid    = "ReadAllowedPrefix"
        Effect = "Allow"

        Action = [
          "s3:GetObject"
        ]

        Resource = [
          "${aws_s3_bucket.secure_bucket.arn}/allowed/*"
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "capstone_reader" {
  role       = aws_iam_role.capstone_reader.name
  policy_arn = aws_iam_policy.capstone_reader.arn
}

# --------------------------------------------------
# Identity-specific detection
# --------------------------------------------------

resource "aws_cloudwatch_log_metric_filter" "capstone_role_get_object" {
  name           = "terraform-capstone-role-getobject"
  log_group_name = aws_cloudwatch_log_group.cloudtrail.name

  pattern = "{ ($.eventSource = \"s3.amazonaws.com\") && ($.eventName = \"GetObject\") && ($.userIdentity.sessionContext.sessionIssuer.userName = \"terraform-capstone-reader-role\") }"

  metric_transformation {
    name      = "CapstoneRoleGetObjectCount"
    namespace = "Security/Terraform"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "capstone_role_burst" {
  alarm_name        = "terraform-capstone-role-getobject-burst"
  alarm_description = "Detects elevated S3 reads by the capstone workload role"

  namespace   = "Security/Terraform"
  metric_name = "CapstoneRoleGetObjectCount"
  statistic   = "Sum"
  period      = 60

  comparison_operator = "GreaterThanThreshold"
  threshold           = 5
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  treat_missing_data  = "notBreaching"

  tags = {
    Environment = var.environment
    Purpose     = "security-capstone"
    ManagedBy   = "terraform"
  }
}

resource "aws_iam_role_policy" "capstone_containment" {
  name = "terraform-capstone-containment"
  role = aws_iam_role.capstone_reader.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "ContainCompromisedRole"
        Effect = "Deny"

        Action = [
          "s3:*"
        ]

        Resource = [
          aws_s3_bucket.secure_bucket.arn,
          "${aws_s3_bucket.secure_bucket.arn}/*"
        ]
      }
    ]
  })
}
