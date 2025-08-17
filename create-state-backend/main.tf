# AWS Resources for the S3 Backend and DynamoDB Lock Table
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "terraform_state_bucket" {
  bucket = "eventbus-terraform-state-kiran"
  tags = {
    Name        = "Terraform State Lock Table"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }
}

resource "aws_s3_bucket_versioning" "versioning" {
  bucket = aws_s3_bucket.terraform_state_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}


resource "aws_dynamodb_table" "terraform_locks" {
  name         = "eventbus-terraform-locks-kiran"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }

  tags = {
    Name        = "Terraform State Lock Table"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }
}