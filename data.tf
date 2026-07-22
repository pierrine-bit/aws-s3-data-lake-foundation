data "aws_caller_identity" "current" {}

# Platform roles are created in CDEM01 (Lab 1.1) and only looked up here by name,
# so this module stays a pure consumer and never risks drift against them.
data "aws_iam_role" "data_engineer" {
  name = "DataEngineerRole"
}

data "aws_iam_role" "glue_service" {
  name = "GlueServiceRole"
}

data "aws_iam_role" "redshift" {
  name = "RedshiftIAMRole"
}

locals {
  account_id  = data.aws_caller_identity.current.account_id
  bucket_name = "data-lake-${var.environment}-${local.account_id}"
  logs_bucket = "data-lake-${var.environment}-logs-${local.account_id}"
  allowed_role_arns = [
    data.aws_iam_role.data_engineer.arn,
    data.aws_iam_role.glue_service.arn,
    data.aws_iam_role.redshift.arn
  ]
}
