# Terraform - Cognito MFA Protected Actions

> ⚠️ **Disclaimer:** This project started as an experiment to test the idea of using Cognito MFA to protect specific API endpoints, inspired by the AWS blog post [Implement step-up authentication with Amazon Cognito](https://aws.amazon.com/blogs/security/implement-step-up-authentication-with-amazon-cognito-part-1-solution-overview/). The entire codebase — including infrastructure, Lambda functions, and supporting scripts — was built using vibe coding and has not been formally reviewed. The sole purpose was to create a reproducible environment so that readers of the accompanying blog post could quickly spin up a working example. This is far from a production-ready solution: it lacks proper error handling, security hardening, observability, and many other concerns that a real system would require. Do not use this code in production or in any context involving real sensitive data.

Infrastructure as Code (Terraform) for a banking POC that demonstrates **step-up authentication** using AWS Cognito email MFA. It provisions a minimal set of AWS resources to illustrate how sensitive operations (money transfers) can require an additional MFA verification step, while non-sensitive operations (balance check) proceed without extra verification.

📖 This repository is part of a tutorial published on Medium. For the full walkthrough, visit: [https://medium.com/@biagolini/](https://medium.com/@biagolini/)

🖥️ The companion Angular frontend is available at: [github.com/biagolini/AngularCognitoMfaProtectedActions](https://github.com/biagolini/AngularCognitoMfaProtectedActions)

## Architecture Overview

```
┌──────────────┐     ┌───────────────┐     ┌──────────────────┐     ┌──────────┐
│   Angular    │────▶│  API Gateway  │────▶│  Lambda (Python) │────▶│ DynamoDB │
│   Frontend   │     │  + Cognito    │     │  4 functions     │     │ 2 tables │
│              │     │  Authorizer   │     │                  │     │          │
└──────────────┘     └───────────────┘     └──────────────────┘     └──────────┘
                            │                       │
                            │                       │
                     ┌──────▼──────┐         ┌──────▼──────┐
                     │   Cognito   │         │     SES     │
                     │  User Pool  │         │  (email)    │
                     │  (MFA: ON)  │         │             │
                     └─────────────┘         └─────────────┘
```

## AWS Resources Provisioned

| Resource | Description |
|----------|-------------|
| **Cognito User Pool** | Essentials tier, MFA ON (email), SES integration |
| **Cognito App Client** | OAuth2 code flow, scopes: openid, email, profile, aws.cognito.signin.user.admin |
| **API Gateway (REST)** | Cognito Authorizer, CORS enabled, access logging |
| **Lambda Functions (4)** | Python 3.13 — balance, transfer, step-up initiate, step-up verify |
| **DynamoDB Tables (2)** | `accounts` (userId → balance), `pending_transfers` (transferId → transfer data) |
| **S3 Bucket** | Static website hosting for the Angular frontend |
| **CloudWatch Logs** | Lambda logs (7-day retention) + API Gateway access logs |
| **EventBridge Schemas** | Lambda test events auto-created from `examples/` folders |
| **IAM Roles** | Lambda execution role (DynamoDB + Cognito ListUsers), API Gateway CloudWatch role |

## Project Structure

```
├── environments/                  # Environment-specific configurations
│   └── dev/
│       ├── config.tf              # Provider and backend configuration
│       ├── main.tf                # Module call with environment-specific variables
│       ├── backend.hcl.example    # Backend configuration template
│       └── terraform.tfvars.example # Variables template
├── infrastructure/                # Reusable Terraform module
│   ├── aws_s3.tf                  # S3 bucket for frontend hosting
│   ├── aws_cognito.tf             # User Pool, App Client, Domain, Seed Users
│   ├── aws_api_gateway.tf         # REST API, Authorizer, Methods, CORS, Gateway Responses
│   ├── aws_lambda.tf              # 4 Lambda functions, IAM role, permissions
│   ├── aws_dynamodb.tf            # accounts + pending_transfers tables
│   ├── aws_lambda_test_events.tf  # Auto-generated test events from examples/
│   ├── variables.tf               # Module input variables
│   ├── outputs.tf                 # Module outputs (incl. Angular environment snippet)
│   ├── locals.tf                  # Derived values
│   └── lambda_src/
│       ├── fn_balance/            # GET /balance — returns user balance
│       │   ├── index.py
│       │   └── examples/
│       ├── fn_transfer/           # POST /transfer — creates pending transfer
│       │   ├── index.py
│       │   └── examples/
│       ├── fn_stepup_initiate/    # POST /step-up/initiate — sends MFA code
│       │   ├── index.py
│       │   └── examples/
│       └── fn_stepup_verify/      # POST /step-up/verify — verifies code, executes transfer
│           ├── index.py
│           └── examples/
├── scripts/                       # Utility scripts
│   ├── seed_data.py               # Populates DynamoDB with test data
│   └── .env.example               # Seed script configuration template
└── README.md
```

## Prerequisites

- [Terraform](https://www.terraform.io/downloads) >= 1.0
- AWS CLI configured with a profile
- An AWS account with:
  - **SES verified email or domain** (required for Cognito email MFA)
  - SES sandbox is fine for testing (but recipient emails must be verified)
- Python 3 + boto3 + python-dotenv (for the seed script)

## Deployment

### 1. Backend Configuration

Copy the backend configuration template and fill with your S3 state bucket details:

```bash
cd environments/dev
cp backend.hcl.example backend.hcl
```

Edit `backend.hcl`:
```hcl
bucket  = "your-terraform-state-bucket"
key     = "mfa-protected-actions-poc/dev/terraform.tfstate"
region  = "us-east-1"
profile = "your-aws-profile"
```

**Note**: The `backend.hcl` file is ignored by git for security.

### 2. Environment Variables

Copy the variables template and fill with your values:

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:
```hcl
aws_region     = "us-east-1"
aws_profile    = "your-aws-profile"
ses_email_arn  = "arn:aws:ses:us-east-1:123456789012:identity/example.com"
ses_from_email = "no-reply@example.com"
seed_users     = ["user1@example.com", "user2@example.com"]
```

**Note**: The `terraform.tfvars` file is ignored by git for security.

### 3. Deploy

```bash
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan
terraform apply "tfplan"
```

After apply, Terraform outputs an Angular environment configuration snippet:

```
============================================================
Add the following to frontend/src/environments/environment.ts
============================================================

apiUrl: 'https://xxxxxxxxxx.execute-api.xx-xxxx-x.amazonaws.com/dev',
cognito: {
  userPoolId: 'xx-xxxx-x_xxxxxxxxx',
  clientId: 'xxxxxxxxxxxxxxxxxxxxxxxxxx',
  domain: 'https://xxxxxxxx.auth.xx-xxxx-x.amazoncognito.com',
  redirectUri: 'http://localhost:4200/callback',
  logoutUri: 'http://localhost:4200',
},
```

### 4. Verify SES recipient emails (sandbox only)

If your SES is in sandbox mode, verify recipient emails:

```bash
aws ses verify-email-identity --email-address user@example.com --region <your-region>
```

### 5. Seed test data

After deployment, populate DynamoDB with initial balances for your test users.

First, get the seed configuration from Terraform output:

```bash
terraform output seed_data_env
```

Then configure the seed script:

```bash
cd ../../scripts
cp .env.example .env
```

Edit `scripts/.env` with the values from the Terraform output, adjusting the balances as needed:

```env
REGION=us-east-1
AWS_PROFILE=your-aws-profile
ACCOUNTS_TABLE=mfa-protected-actions-poc-accounts
USER_POOL_ID=us-east-1_XXXXXXXXX

# Emails and initial balances (email=balance)
user1@example.com=5000
user2@example.com=250
```

Run the seed script:

```bash
pip install python-dotenv
python3 seed_data.py
```

The script resolves each email to its Cognito `sub` and inserts the account with the specified balance into DynamoDB.

## Transfer Flow (Step-Up Authentication)

1. User calls `GET /balance` → returns current balance (no extra auth)
2. User calls `POST /transfer` with `{ amount, recipientEmail }` → creates PENDING transfer, returns `transferId`
3. User calls `POST /step-up/initiate` with `{ transferId, accessToken }` → sends MFA code to user's email via Cognito
4. User calls `POST /step-up/verify` with `{ transferId, code, accessToken }` → verifies code, debits sender, credits recipient, marks transfer COMPLETED

## Key Technical Details

- **Email MFA requires Cognito Essentials tier** (or Plus) — Standard tier does not support it
- **Email MFA requires SES** (`DEVELOPER` mode) — `COGNITO_DEFAULT` is rejected by AWS
- **API Gateway Cognito Authorizer validates the `id_token`**, not the `access_token`
- **Step-up Lambda functions receive the `access_token` in the request body** (needed for Cognito `GetUserAttributeVerificationCode` and `VerifyUserAttribute` API calls)
- **The `aws.cognito.signin.user.admin` scope** is required for the access token to call Cognito user attribute APIs
- **Cognito rejects HTTP callback URLs** except for `localhost` — S3 static website URLs cannot be used as callbacks
- **Gateway Responses** are configured for `DEFAULT_4XX` and `DEFAULT_5XX` to include CORS headers on error responses

## Cleanup

```bash
cd environments/dev
terraform destroy
```

## Contributing

Contributions are welcome! Feel free to open issues or submit pull requests.

## License

This project is open source and available under the [MIT License](LICENSE).
