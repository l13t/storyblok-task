# State for this stack only. Backend blocks cannot use variables, so values are literal.
terraform {
  backend "s3" {
    bucket  = "cloudnova-prod-tfstate"
    key     = "60-observability/terraform.tfstate"
    region  = "eu-central-1"
    encrypt = true
    # Without kms_key_id Terraform sends an explicit AES256 header and the
    # bucket's CMK default is bypassed (the bucket policy denies that write).
    kms_key_id   = "alias/cloudnova-prod-tfstate"
    use_lockfile = true # S3-native locking, no DynamoDB table
  }
}
