# Dedicated bucket for S3 server access logs and the CloudTrail trail, kept
# separate from the data lake so audit evidence has its own access surface.
# It uses BucketOwnerPreferred + a log-delivery-write ACL (not the data lake's
# stricter BucketOwnerEnforced), because the S3 log delivery group writes via
# ACL, which BucketOwnerEnforced would reject.

resource "aws_s3_bucket" "logs" {
  bucket = local.logs_bucket
  # force_destroy eases teardown in this lab; set false in production.
  force_destroy = true
  tags          = { Name = local.logs_bucket }
}

resource "aws_s3_bucket_public_access_block" "logs" {
  bucket                  = aws_s3_bucket.logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule { object_ownership = "BucketOwnerPreferred" }
}

resource "aws_s3_bucket_acl" "logs" {
  depends_on = [aws_s3_bucket_ownership_controls.logs]
  bucket     = aws_s3_bucket.logs.id
  acl        = "log-delivery-write"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
    bucket_key_enabled = true
  }
}

# Bound audit-log storage: tier to Glacier after 90 days, delete after ~2 years.
resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id

  rule {
    id     = "expire-audit-logs"
    status = "Enabled"
    filter {}
    transition {
      days          = 90
      storage_class = "GLACIER"
    }
    expiration { days = 730 }
  }
}
