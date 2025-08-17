# GitHub OIDC Integration with GitHub Actions

This guide demonstrates how to set up OpenID Connect (OIDC) authentication between GitHub Actions and external services, eliminating the need for long-lived secrets and providing enhanced security through short-lived tokens.

![OIDC Github Actions Flow diagram](images/IMG_5_githubactions_oidc_aws_tf_provisioning.png)

## Table of Contents

- [Overview](#overview)
- [Prerequisites](#prerequisites)
- [Setup Process](#setup-process)
- [Configuration Examples](#configuration-examples)
- [Troubleshooting](#troubleshooting)
- [Security Considerations](#security-considerations)
- [References](#references)

## Overview

GitHub OIDC allows your GitHub Actions workflows to authenticate with cloud providers and other services without storing long-lived credentials as repository secrets. Instead, GitHub provides short-lived JWT tokens that can be exchanged for access tokens from your target service.

### Benefits

- **Enhanced Security**: No long-lived secrets stored in repositories
- **Automatic Token Rotation**: Tokens are short-lived and automatically refreshed
- **Fine-grained Access Control**: Tokens can be scoped to specific repositories, branches, or environments
- **Audit Trail**: Better tracking of authentication events

## Prerequisites

- GitHub repository with Actions enabled
- Administrator access to your target cloud provider/service
- Basic understanding of GitHub Actions workflows
- Knowledge of your target service's OIDC/IAM configuration

## Setup Process

### Step 1: Configure Your Cloud Provider

First, you need to set up an OIDC identity provider in your target service (AWS, Azure, GCP, etc.).



**Key Configuration Points:**
- **Provider URL**: `https://token.actions.githubusercontent.com`
- **Audience**: `sts.amazonaws.com` (for AWS) or your service-specific audience
- **Thumbprint**: GitHub's OIDC thumbprint (check current values in documentation)

### Step 2: Create IAM Role/Permissions

Create an IAM role or equivalent that trusts the GitHub OIDC provider and has the necessary permissions for your workflow.


**Trust Policy Example (AWS):**
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::ACCOUNT-ID:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": "repo:YOUR-ORG/YOUR-REPO:*"
        }
      }
    }
  ]
}
```

### Step 3: Configure Repository Settings

Set up any necessary repository-level configurations or environment variables.


Add the following repository secrets/variables:
- `ROLE_ARN`: The ARN of the role created in Step 2
- `AWS_REGION`: Your target AWS region (if using AWS)
- Any other service-specific configuration values

### Step 4: Update GitHub Actions Workflow

Modify your GitHub Actions workflow to use OIDC authentication instead of traditional secrets.

![Workflow Configuration](images/IMG_1_WORKFLOW.png)

## Configuration Examples

### AWS Example

```yaml
name: Deploy to AWS
on:
  push:
    branches: [main]

permissions:
  id-token: write   # This is required for requesting the JWT
  contents: read    # This is required for actions/checkout

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Configure AWS credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
          role-session-name: GitHubActions
          aws-region: ${{ secrets.AWS_REGION }}

      - name: Deploy to S3
        run: |
          aws s3 sync ./dist s3://my-bucket
```

### Step 5: Trigger GitHub Actions Workflow

![Trigger Workflow](images/IMG_2_TRIGGER_WORLFLOW.png)

### Step 6: Automated python publish events

![Publish event](images/IMG_3_AUTOMATED_PUB_EVENT.png)



## Troubleshooting

### Common Issues

1. **Permission Denied Errors**
   - Verify the trust policy includes your repository
   - Check that the role has necessary permissions
   - Ensure the workflow has `id-token: write` permission

2. **OIDC Provider Not Found**
   - Verify the provider URL is correct
   - Check that the provider is properly configured in your cloud service
   - Confirm the thumbprint is up to date

3. **Token Validation Failures**
   - Check audience configuration
   - Verify subject claim filtering
   - Ensure workflow is running from expected branch/environment

### Debug Steps

1. Enable workflow debug logging:
   ```yaml
   env:
     ACTIONS_RUNNER_DEBUG: true
     ACTIONS_STEP_DEBUG: true
   ```

2. Inspect the JWT token claims (do not log sensitive information):
   ```yaml
   - name: Debug OIDC Token
     run: |
       echo "GitHub token subject: ${{ github.token }}"
       # Use jwt.io or similar to decode and inspect claims
   ```

## Security Considerations

### Best Practices

1. **Restrict Subject Claims**: Use specific repository, branch, or environment filters
2. **Minimal Permissions**: Grant only the permissions needed for your workflow
3. **Regular Audits**: Review and rotate OIDC configurations regularly
4. **Environment Protection**: Use GitHub environments for sensitive deployments
5. **Conditional Access**: Implement additional conditions based on your security requirements

### Subject Claim Examples

```json
{
  "StringLike": {
    "token.actions.githubusercontent.com:sub": [
      "repo:myorg/myrepo:ref:refs/heads/main",
      "repo:myorg/myrepo:environment:production"
    ]
  }
}
```

## References

- [GitHub OIDC Documentation](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/about-security-hardening-with-openid-connect)
- [AWS IAM OIDC Documentation](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_providers_create_oidc.html)

---

## Contributing

Feel free to submit issues and pull requests to improve this guide. Please include:
- Clear description of the problem or enhancement
- Steps to reproduce (for issues)
- Expected vs actual behavior
- Screenshots if applicable

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.