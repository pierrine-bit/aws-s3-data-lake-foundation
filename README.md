# Lab 2.1 – S3 Data Lake Foundation

Terraform module for provisioning the storage foundation of an AWS data platform. It creates a secure, versioned Amazon S3 data lake with AWS Glue Catalog integration, Amazon Athena support, and audit logging through AWS CloudTrail.

## Architecture

This module provisions:

- Amazon S3 data lake bucket
- Amazon S3 logs bucket
- AWS CloudTrail
- AWS Glue Data Catalog
- Athena-ready sample table
- GitHub Actions OIDC role for CI/CD

The infrastructure separates platform data from audit logs and restricts access to the platform IAM roles created in Lab 1.1 and GitHub Actions using OpenID Connect (OIDC).

## Requirements

| Requirement | Version |
|------------|---------|
| Terraform | >= 1.5.0 |
| AWS CLI | >= 2.x |
| AWS Region | `eu-west-1` |

AWS credentials must be configured using:

```bash
aws configure
```

This module depends on Lab 1.1, which must provision the following IAM roles:

- `DataEngineerRole`
- `GlueServiceRole`
- `RedshiftIAMRole`

## Project Structure

```text
lab-2.1-s3/
├── data.tf
├── s3_data_lake.tf
├── s3_logs.tf
├── cloudtrail.tf
├── glue.tf
├── backend.tf
├── providers.tf
├── versions.tf
├── variables.tf
├── outputs.tf
├── bootstrap/
└── .github/workflows/
```

## Infrastructure

| Resource | Purpose |
|----------|---------|
| S3 Data Lake Bucket | Stores platform datasets |
| S3 Logs Bucket | Stores S3 Access Logs and CloudTrail logs |
| CloudTrail | Multi-region audit logging |
| Glue Database | `raw_data` |
| Glue Table | `test_customers` |
| GitHub OIDC Role | GitHub Actions authentication |

## Data Lake Layout

```text
raw/
processed/
curated/
temp/
archive/
```

## Security

The module applies the following controls:

- AES-256 server-side encryption
- HTTPS-only bucket access
- Bucket versioning
- Block Public Access
- Least-privilege IAM access
- CloudTrail auditing
- S3 Server Access Logging

## Bootstrap

Configure the GitHub repository information in `bootstrap/terraform.tfvars`, then deploy the bootstrap module:

```bash
cd bootstrap

terraform init
terraform apply
```

Add the generated `github_actions_role_arn` to your GitHub repository as the following secret:

```text
AWS_OIDC_ROLE_ARN
```

## Deployment

### GitHub Actions

Run the **Lab 2.1 – S3 Data Lake Foundation** workflow from the **Actions** tab and choose one of:

- `plan`
- `apply`
- `destroy`

For `plan` and `apply`, the workflow first runs:

- `terraform fmt`
- `terraform validate`
- Checkov security scan

`destroy` runs directly without these checks.

### Local Deployment

```bash
terraform init
terraform plan
terraform apply
```

To remove the infrastructure:

```bash
terraform destroy
```

## Remote State

Terraform state is stored in Amazon S3.

| Setting | Value |
|---------|-------|
| Bucket | `cdem01-tfstate` |
| Key | `lab-2.1-s3/terraform.tfstate` |
| Region | `eu-west-1` |

To initialize without the remote backend:

```bash
terraform init -backend=false
```

## Outputs

The module exports resource identifiers through `outputs.tf` for use by downstream Terraform modules and future labs.

## Notes

- `force_destroy = true` is enabled to simplify cleanup in this lab environment.
- Minor bucket policy differences during `terraform plan` are expected because AWS returns IAM principals as internal identifiers.