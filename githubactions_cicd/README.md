# Securing GitHub Actions with AWS OIDC: A Complete Guide to Passwordless Authentication

When working with GitHub Actions to deploy infrastructure to AWS, one of the biggest security challenges is credential management. Traditional approaches involve storing AWS access keys as GitHub secrets, creating potential security vulnerabilities and maintenance overhead. Enter OpenID Connect (OIDC) - a modern solution that eliminates the need for long-lived credentials entirely.

## The Problem with Traditional AWS Credentials in CI/CD

Most teams start their GitHub Actions journey by storing AWS access keys and secret keys as repository secrets. While this works, it introduces several security concerns:

- **Long-lived credentials**: Access keys don't expire automatically, creating potential security risks
- **Secret sprawl**: Credentials need to be managed across multiple repositories
- **Limited auditability**: It's difficult to track which workflows are using specific credentials
- **Rotation complexity**: Updating credentials requires manual intervention across all repositories

## Enter OIDC: The Modern Solution

OpenID Connect (OIDC) allows GitHub Actions to authenticate with AWS using short-lived tokens instead of permanent credentials. Here's how it works:

1. GitHub Actions generates a JWT token containing information about the workflow
2. AWS validates this token against a configured OIDC identity provider
3. If valid, AWS issues temporary credentials for the specified role
4. The workflow uses these temporary credentials to interact with AWS services

This approach provides several advantages:
- **No stored secrets**: Eliminates the need for long-lived AWS credentials
- **Fine-grained access control**: Permissions can be scoped to specific repositories and branches
- **Automatic rotation**: Tokens are short-lived and automatically refreshed
- **Better auditability**: CloudTrail logs show exactly which workflows assumed roles and when

## Implementation with Terraform

Let's walk through setting up AWS OIDC for GitHub Actions using Terraform. The complete setup involves three main components:

### 1. OIDC Identity Provider

First, we create an OIDC identity provider that establishes trust between AWS and GitHub:

```hcl
resource "aws_iam_openid_connect_provider" "github_actions" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780fa86"]
  
  tags = {
    Name        = "GitHubActionsOIDCProvider"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }
}
```

The thumbprint is crucial for security - it validates GitHub's SSL certificate. Always verify you're using the current thumbprint from GitHub's documentation.

### 2. IAM Role with Trust Policy

Next, we create an IAM role that GitHub Actions can assume. The trust policy is where the magic happens:

```hcl
resource "aws_iam_role" "github_actions_deployer" {
  name = "GitHubActions-TerraformDeployer"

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
            "${replace(aws_iam_openid_connect_provider.github_actions.url, "https://", "")}:sub" : "repo:kirananil007/eventbus-sqs:*"
          }
        }
      }
    ]
  })
}
```

### 3. Security Through Conditions

The most important security feature is in the `Condition` block:

- **StringEquals condition**: Validates the audience (`aud`) claim matches "sts.amazonaws.com"
- **StringLike condition**: Restricts access to specific repositories using the subject (`sub`) claim

The subject claim format is `repo:OWNER/REPOSITORY:ref:refs/heads/BRANCH`. You can customize this to be more restrictive:

```hcl
# Only allow main branch
"repo:kirananil007/eventbus-sqs:ref:refs/heads/main"

# Allow any branch in the repository
"repo:kirananil007/eventbus-sqs:*"

# Allow multiple repositories
["repo:kirananil007/eventbus-sqs:*", "repo:kirananil007/another-repo:*"]
```

### 4. IAM Permissions Policy

Finally, attach a policy with the minimum required permissions for your use case:

```hcl
resource "aws_iam_policy" "github_actions_deployer_policy" {
  name        = "GitHubActions-TerraformDeployerPolicy"
  description = "Permissions for GitHub Actions to deploy EventBridge and SQS resources"

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = [
          "events:*",
          "sqs:*",
          "sns:*",
          "iam:PassRole",
          "s3:*",
          "dynamodb:*"
        ],
        Resource = "*"
      }
    ]
  })
}
```

## Using OIDC in GitHub Actions Workflows

Once your infrastructure is deployed, update your GitHub Actions workflow:

```yaml
name: Deploy Infrastructure

on:
  push:
    branches: [main]

permissions:
  id-token: write   # Required for OIDC token generation
  contents: read    # Required for checkout

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Configure AWS credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::ACCOUNT-ID:role/GitHubActions-TerraformDeployer
          role-session-name: GitHubActionsSession
          aws-region: us-east-1

      - name: Deploy with Terraform
        run: |
          terraform init
          terraform plan
          terraform apply -auto-approve
```

Key points:
- **permissions**: The `id-token: write` permission is essential for OIDC token generation
- **role-to-assume**: Use the ARN of the role you created
- **No secrets required**: Notice there are no AWS_ACCESS_KEY_ID or AWS_SECRET_ACCESS_KEY secrets

## Security Best Practices

### 1. Principle of Least Privilege
Only grant the minimum permissions required for your workflows. In the example above, we grant broad permissions for demonstration, but in production, be more specific:

```hcl
Action = [
  "events:PutRule",
  "events:DeleteRule",
  "events:PutTargets",
  "events:RemoveTargets",
  "sqs:CreateQueue",
  "sqs:DeleteQueue"
]
```

### 2. Repository and Branch Restrictions
Use specific conditions to limit which repositories and branches can assume the role:

```hcl
StringLike = {
  "token.actions.githubusercontent.com:sub": [
    "repo:myorg/prod-repo:ref:refs/heads/main",
    "repo:myorg/staging-repo:ref:refs/heads/develop"
  ]
}
```

### 3. Environment-Specific Roles
Create separate roles for different environments:

```hcl
# Production role - only main branch
resource "aws_iam_role" "github_actions_prod" {
  # ... trust policy with main branch only
}

# Development role - any feature branch
resource "aws_iam_role" "github_actions_dev" {
  # ... trust policy with broader branch access
}
```

### 4. Regular Auditing
Use AWS CloudTrail to monitor role assumptions and ensure only authorized workflows are accessing your resources.

## Troubleshooting Common Issues

### Invalid Thumbprint
If you encounter authentication errors, verify the thumbprint is current. GitHub occasionally rotates their certificates.

### Token Claims Mismatch
Check that your `sub` condition matches the actual repository and branch. You can inspect the JWT token in your workflow logs for debugging.

### Permission Boundaries
If your organization uses permission boundaries, ensure your OIDC role complies with those policies.

## Conclusion

Implementing OIDC for GitHub Actions significantly improves your security posture by eliminating long-lived credentials and providing fine-grained access control. While the initial setup requires more configuration than storing access keys, the long-term benefits in security, auditability, and maintenance make it worthwhile.

The Terraform configuration shown above provides a solid foundation that you can customize for your specific needs. Remember to follow the principle of least privilege and regularly audit your access patterns to maintain a secure CI/CD pipeline.

By adopting OIDC, you're not just improving security - you're also embracing modern cloud-native authentication patterns that will serve your organization well as it scales.

---

*Ready to implement OIDC in your GitHub Actions? Start with the Terraform code above and gradually tighten permissions as you understand your workflow requirements better. Your future self (and security team) will thank you.*