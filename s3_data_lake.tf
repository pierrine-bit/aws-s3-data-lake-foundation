# The platform's canonical data store: private, versioned, SSE-encrypted,
# TLS-only, organised into prefix zones with per-zone lifecycle rules. Tagged
# DataLakeRole=primary so downstream labs discover it by tag, not by name.

resource "aws_s3_bucket" "data_lake" {
  bucket = local.bucket_name
  # force_destroy eases teardown in this lab; set false in production so a
  # non-empty bucket can't be deleted by an accidental destroy.
  force_destroy = true
  # DataLakeRole distinguishes this bucket from the logs bucket for other labs'
  # tag-based lookups (aws_resourcegroupstaggingapi_resources) — lets Lab 2.2/2.3
  # find this bucket without needing to know or reconstruct its naming convention.
  tags = { Name = local.bucket_name, DataLakeRole = "primary" }
}

# Security baseline

resource "aws_s3_bucket_public_access_block" "data_lake" {
  bucket                  = aws_s3_bucket.data_lake.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "data_lake" {
  bucket = aws_s3_bucket.data_lake.id
  rule { object_ownership = "BucketOwnerEnforced" }
}

resource "aws_s3_bucket_versioning" "data_lake" {
  bucket = aws_s3_bucket.data_lake.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "data_lake" {
  bucket = aws_s3_bucket.data_lake.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
    bucket_key_enabled = true
  }
}

# Ship S3 server access logs to the dedicated logs bucket (see s3_logs.tf).
resource "aws_s3_bucket_logging" "data_lake" {
  bucket        = aws_s3_bucket.data_lake.id
  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "s3-access-logs/"
}

# Resource policy: TLS-only, encryption-on-write, platform-roles allow-list

resource "aws_s3_bucket_policy" "data_lake" {
  bucket = aws_s3_bucket.data_lake.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceHTTPS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          "arn:aws:s3:::${local.bucket_name}",
          "arn:aws:s3:::${local.bucket_name}/*"
        ]
        Condition = { Bool = { "aws:SecureTransport" = "false" } }
      },
      {
        Sid       = "DenyUnencryptedUploads"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "arn:aws:s3:::${local.bucket_name}/*"
        # Plain StringNotEquals (not the IfExists variant): a missing header
        # evaluates the condition as false, so requests with no SSE header
        # (AWS services, aws s3 cp) fall through to the bucket's default
        # AES256 encryption instead of being denied. IfExists would invert
        # this — a missing header would evaluate to true and deny the
        # request, which is what broke AWS DataSync's bucket-access check.
        Condition = {
          StringNotEquals = { "s3:x-amz-server-side-encryption" = "AES256" }
        }
      },
      # Explicit allow-list for audit visibility — access is already governed by
      # each role's own IAM identity policy, this just makes the intended set of
      # accessing roles visible directly in the bucket's resource policy.
      {
        Sid       = "AllowPlatformRolesOnly"
        Effect    = "Allow"
        Principal = { AWS = local.allowed_role_arns }
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:ListBucket",
          "s3:DeleteObject",
          "s3:GetBucketLocation",
          "s3:AbortMultipartUpload",
          "s3:ListMultipartUploadParts"
        ]
        Resource = [
          "arn:aws:s3:::${local.bucket_name}",
          "arn:aws:s3:::${local.bucket_name}/*"
        ]
      }
    ]
  })
}

# Lifecycle: cost tiering per zone

resource "aws_s3_bucket_lifecycle_configuration" "data_lake" {
  bucket = aws_s3_bucket.data_lake.id

  rule {
    id     = "processed-data-lifecycle"
    status = "Enabled"
    filter { prefix = "processed/" }
    transition {
      days          = 90
      storage_class = "GLACIER"
    }
    transition {
      days          = 180
      storage_class = "DEEP_ARCHIVE"
    }
  }

  rule {
    id     = "temp-data-cleanup"
    status = "Enabled"
    filter { prefix = "temp/" }
    expiration { days = 1 }
  }

  rule {
    id     = "archive-data-lifecycle"
    status = "Enabled"
    filter { prefix = "archive/" }
    transition {
      days          = 30
      storage_class = "DEEP_ARCHIVE"
    }
    expiration { days = 2555 }
  }

  # Reclaim storage from superseded object versions (versioning is enabled)
  # and from abandoned multipart uploads — both apply bucket-wide.
  rule {
    id     = "expire-noncurrent-versions"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }

  rule {
    id     = "abort-incomplete-multipart-uploads"
    status = "Enabled"
    filter {}
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# Zone layout & seed data

resource "aws_s3_object" "folders" {
  for_each               = toset(["raw/", "processed/", "curated/", "temp/", "archive/"])
  bucket                 = aws_s3_bucket.data_lake.id
  key                    = each.value
  content                = ""
  server_side_encryption = "AES256"
}

# Test data — lives in its own subfolder so the Glue table location
# (raw/test_customers/) doesn't also pick up other CSVs that land under raw/
# (e.g. Lab 2.2's on-prem simulator files), which have different schemas.
resource "aws_s3_object" "test_customers" {
  bucket                 = aws_s3_bucket.data_lake.id
  key                    = "raw/test_customers/test_customers.csv"
  content_type           = "text/csv"
  server_side_encryption = "AES256"
  # Content lines are indented to match the closing CSV marker so <<- strips
  # exactly 2 spaces and the resulting object has no leading whitespace per line.
  content = <<-CSV
  customer_id,name,email,signup_date,region
  C001,Alice Johnson,alice@example.com,2024-01-15,us-east
  C002,Bob Smith,bob@example.com,2024-02-20,us-west
  C003,Carol White,carol@example.com,2024-03-10,eu-west
  CSV
}
