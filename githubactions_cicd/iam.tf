terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  backend "s3" {
    bucket         = "eventbus-terraform-state-kiran"
    key            = "iam-githubactions/dev.tfstate"
    region         = "us-east-1"
    dynamodb_table = "eventbus-terraform-locks-kiran"
    encrypt        = true
  }
}

provider "aws" {
  region = "us-east-1"
}

# AWS OIDC Identity Provider for GitHub Actions
resource "aws_iam_openid_connect_provider" "github_actions" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780fa86"] # As of July 2025, this is a common thumbprint.                                                                                                                            
  tags = {
    Name        = "GitHubActionsOIDCProvider"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }
}

# IAM Role for GitHub Actions
resource "aws_iam_role" "github_actions_deployer" {
  name = "GitHubActions-TerraformDeployer"

  # Trust policy that allows GitHub's OIDC provider to assume role
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Principal = {
          Federated = aws_iam_openid_connect_provider.github_actions.arn
        },
        Action = "sts:AssumeRoleWithWebIdentity",
        Condition = {
          StringEquals = {
            "${replace(aws_iam_openid_connect_provider.github_actions.url, "https://", "")}:aud" : "sts.amazonaws.com"
          },
          StringLike = {
            "${replace(aws_iam_openid_connect_provider.github_actions.url, "https://", "")}:sub" : "repo:kirananil007/eventbridge-sqs-oidc:*"
          }
        }
      }
    ]
  })
  tags = {
    Name        = "GitHubActionsTerraformDeployerRole"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }
}

# IAM Policy for the Role
resource "aws_iam_policy" "github_actions_deployer_policy" {
  name        = "GitHubActions-TerraformDeployerPolicy"
  description = "Permissions for GitHub Actions to deploy EventBridge and SQS resources"

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = [
          "events:PutRule",
          "events:DeleteRule",
          "events:PutTargets",
          "events:RemoveTargets",
          "events:DescribeRule",
          "events:ListRules",
          "events:TagResource",
          "events:UntagResource",
          "events:CreateEventBus",
          "events:DeleteEventBus",
          "events:DescribeEventBus",
          "events:ListTagsForResource",
          "events:ListTargetsByRule",
          "s3:*",
          "events:*",
          "dynamodb:*",
          "sqs:CreateQueue",
          "sqs:DeleteQueue",
          "sqs:GetQueueUrl",
          "sqs:GetQueueAttributes",
          "sqs:SetQueueAttributes",
          "sqs:SendMessage",
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:ListQueues",
          "sqs:TagQueue",
          "sqs:UntagQueue",
          "sqs:listqueuetags",
          "iam:PassRole",
          "iam:AttachRolePolicy",
          "iam:DetachRolePolicy",
          "iam:PutRolePolicy",
          "iam:DeleteRolePolicy",
          "iam:GetRole",
          "iam:ListRolePolicies",
          "iam:ListAttachedRolePolicies",
          "SNS:CreateTopic",
          "SNS:TagResource",
          "SNS:GetTopicAttributes",
          "SNS:ListTagsForResource",
          "SNS:DeleteTopic",
          "SNS:*",
          "cloudwatch:*"
        ],
        Resource = "*"
      }
    ]
  })
  tags = {
    Name        = "EventBridgeSQSDeployPolicy"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }

}

# Attach the Policy to the Role
resource "aws_iam_role_policy_attachment" "github_actions_deployer_attach" {
  role       = aws_iam_role.github_actions_deployer.name
  policy_arn = aws_iam_policy.github_actions_deployer_policy.arn
}

