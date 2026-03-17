# ============================================================================
# Environment: dev
# ============================================================================

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "aws_profile" {
  description = "AWS CLI profile name"
  type        = string
}

variable "ses_email_arn" {
  description = "ARN of the SES verified email/domain"
  type        = string
}

variable "ses_from_email" {
  description = "Sender email for Cognito messages"
  type        = string
}

variable "seed_users" {
  description = "List of emails to pre-register in Cognito"
  type        = list(string)
  default     = []
}

locals {
  tags = {
    env       = "dev"
    managedby = "terraform"
    project   = "mfa-protected-actions-poc"
  }
}

module "main" {
  source = "../../infrastructure"

  project_prefix = "mfa-protected-actions-poc"
  aws_region     = var.aws_region
  ses_email_arn  = var.ses_email_arn
  ses_from_email = var.ses_from_email
  seed_users     = var.seed_users
}

# ============================================================================
# Outputs
# ============================================================================

output "frontend_bucket_name" {
  value = module.main.frontend_bucket_name
}

output "frontend_website_url" {
  value = module.main.frontend_website_url
}

output "cognito_user_pool_id" {
  value = module.main.cognito_user_pool_id
}

output "cognito_client_id" {
  value = module.main.cognito_client_id
}

output "cognito_domain" {
  value = module.main.cognito_domain
}

output "api_gateway_url" {
  value = module.main.api_gateway_url
}

output "angular_environment_config" {
  value = module.main.angular_environment_config
}

output "seed_data_env" {
  value = module.main.seed_data_env
}
