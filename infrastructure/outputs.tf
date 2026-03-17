# ============================================================================
# Outputs
# ============================================================================
output "frontend_bucket_name" {
  description = "Nome do bucket S3 do frontend"
  value       = aws_s3_bucket.frontend.id
}

output "frontend_website_url" {
  description = "URL do website estático S3"
  value       = "http://${aws_s3_bucket_website_configuration.frontend.website_endpoint}"
}

output "cognito_user_pool_id" {
  description = "ID do Cognito User Pool"
  value       = aws_cognito_user_pool.main.id
}

output "cognito_client_id" {
  description = "ID do App Client do Cognito"
  value       = aws_cognito_user_pool_client.web.id
}

output "cognito_domain" {
  description = "Domínio do Cognito para Managed Login"
  value       = "${aws_cognito_user_pool_domain.main.domain}.auth.${var.aws_region}.amazoncognito.com"
}

output "api_gateway_url" {
  description = "URL base do API Gateway"
  value       = aws_api_gateway_stage.main.invoke_url
}

output "angular_environment_config" {
  description = "Configuration snippet for Angular environment.ts"
  value       = <<-EOT
  ============================================================
  Add the following to src/environments/environment.ts
  ============================================================

  export const environment = {
    apiUrl: '${aws_api_gateway_stage.main.invoke_url}',
    cognito: {
      userPoolId: '${aws_cognito_user_pool.main.id}',
      clientId: '${aws_cognito_user_pool_client.web.id}',
      domain: 'https://${aws_cognito_user_pool_domain.main.domain}.auth.${var.aws_region}.amazoncognito.com',
      redirectUri: 'http://localhost:4200/callback',
      logoutUri: 'http://localhost:4200',
    },
  };

  ============================================================
  Deploy to S3
  ============================================================

  ng build
  aws s3 sync dist/frontend/browser s3://${aws_s3_bucket.frontend.id} --profile <your-aws-profile>
  EOT
}

output "seed_data_env" {
  description = "Environment variables for scripts/seed_data.py"
  value       = <<-EOT
  ============================================================
  Copy the following to scripts/.env
  ============================================================

  AWS_PROFILE=<replace-with-your-aws-profile-name>
  REGION=${var.aws_region}
  ACCOUNTS_TABLE=${aws_dynamodb_table.accounts.name}
  USER_POOL_ID=${aws_cognito_user_pool.main.id}
  %{for user in aws_cognito_user.seed~}
${user.username}=100
  %{endfor~}
  EOT
}
