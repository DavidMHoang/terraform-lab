variable "aws_region" {
  default = "us-west-2"
}

variable "bucket_name" {
  description = "Globally unique name for the secure log bucket"
  type        = string
}

variable "environment" {
  default = "lab"
}

variable "terraform_user_name" {
  description = "IAM user allowed to assume the capstone reader role"
  type        = string
}
