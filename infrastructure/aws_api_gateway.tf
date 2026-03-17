# ============================================================================
# API Gateway - REST API
# ============================================================================

resource "aws_api_gateway_rest_api" "main" {
  name        = "${var.project_prefix}-api"
  description = "Step-Up Auth POC API"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  tags = {
    Name = "${var.project_prefix}-api"
  }
}

# ============================================================================
# Cognito Authorizer
# ============================================================================

resource "aws_api_gateway_authorizer" "cognito" {
  name            = "cognito-authorizer"
  rest_api_id     = aws_api_gateway_rest_api.main.id
  type            = "COGNITO_USER_POOLS"
  provider_arns   = [aws_cognito_user_pool.main.arn]
  identity_source = "method.request.header.Authorization"
}

# ============================================================================
# Resources
# ============================================================================

# /balance
resource "aws_api_gateway_resource" "balance" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_rest_api.main.root_resource_id
  path_part   = "balance"
}

# /transfer
resource "aws_api_gateway_resource" "transfer" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_rest_api.main.root_resource_id
  path_part   = "transfer"
}

# /step-up
resource "aws_api_gateway_resource" "step_up" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_rest_api.main.root_resource_id
  path_part   = "step-up"
}

# /step-up/initiate
resource "aws_api_gateway_resource" "step_up_initiate" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_resource.step_up.id
  path_part   = "initiate"
}

# /step-up/verify
resource "aws_api_gateway_resource" "step_up_verify" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_resource.step_up.id
  path_part   = "verify"
}

# ============================================================================
# Methods + Integrations (using locals to reduce repetition)
# ============================================================================

locals {
  api_endpoints = {
    balance = {
      resource_id = aws_api_gateway_resource.balance.id
      http_method = "GET"
      lambda_uri  = aws_lambda_function.functions["balance"].invoke_arn
    }
    transfer = {
      resource_id = aws_api_gateway_resource.transfer.id
      http_method = "POST"
      lambda_uri  = aws_lambda_function.functions["transfer"].invoke_arn
    }
    stepup_initiate = {
      resource_id = aws_api_gateway_resource.step_up_initiate.id
      http_method = "POST"
      lambda_uri  = aws_lambda_function.functions["stepup_initiate"].invoke_arn
    }
    stepup_verify = {
      resource_id = aws_api_gateway_resource.step_up_verify.id
      http_method = "POST"
      lambda_uri  = aws_lambda_function.functions["stepup_verify"].invoke_arn
    }
  }
}

resource "aws_api_gateway_method" "endpoints" {
  for_each = local.api_endpoints

  rest_api_id   = aws_api_gateway_rest_api.main.id
  resource_id   = each.value.resource_id
  http_method   = each.value.http_method
  authorization = "COGNITO_USER_POOLS"
  authorizer_id = aws_api_gateway_authorizer.cognito.id
}

resource "aws_api_gateway_integration" "endpoints" {
  for_each = local.api_endpoints

  rest_api_id             = aws_api_gateway_rest_api.main.id
  resource_id             = each.value.resource_id
  http_method             = aws_api_gateway_method.endpoints[each.key].http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = each.value.lambda_uri
}

# ============================================================================
# CORS - OPTIONS methods
# ============================================================================

locals {
  cors_resources = {
    balance         = aws_api_gateway_resource.balance.id
    transfer        = aws_api_gateway_resource.transfer.id
    stepup_initiate = aws_api_gateway_resource.step_up_initiate.id
    stepup_verify   = aws_api_gateway_resource.step_up_verify.id
  }
}

resource "aws_api_gateway_method" "cors" {
  for_each = local.cors_resources

  rest_api_id   = aws_api_gateway_rest_api.main.id
  resource_id   = each.value
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "cors" {
  for_each = local.cors_resources

  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = each.value
  http_method = aws_api_gateway_method.cors[each.key].http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "cors" {
  for_each = local.cors_resources

  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = each.value
  http_method = aws_api_gateway_method.cors[each.key].http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Origin"  = true
  }
}

resource "aws_api_gateway_integration_response" "cors" {
  for_each = local.cors_resources

  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = each.value
  http_method = aws_api_gateway_method.cors[each.key].http_method
  status_code = aws_api_gateway_method_response.cors[each.key].status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,Authorization'"
    "method.response.header.Access-Control-Allow-Methods" = "'GET,POST,OPTIONS'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }
}

# ============================================================================
# Gateway Responses (CORS headers on error responses)
# ============================================================================

locals {
  gateway_responses = ["DEFAULT_4XX", "DEFAULT_5XX"]
}

resource "aws_api_gateway_gateway_response" "cors" {
  for_each = toset(local.gateway_responses)

  rest_api_id   = aws_api_gateway_rest_api.main.id
  response_type = each.value

  response_parameters = {
    "gatewayresponse.header.Access-Control-Allow-Origin"  = "'*'"
    "gatewayresponse.header.Access-Control-Allow-Headers" = "'Content-Type,Authorization'"
    "gatewayresponse.header.Access-Control-Allow-Methods" = "'GET,POST,OPTIONS'"
  }
}

# ============================================================================
# Deployment + Stage
# ============================================================================

resource "aws_api_gateway_deployment" "main" {
  rest_api_id = aws_api_gateway_rest_api.main.id

  triggers = {
    redeployment = sha256(jsonencode([
      aws_api_gateway_method.endpoints,
      aws_api_gateway_integration.endpoints,
      aws_api_gateway_method.cors,
      aws_api_gateway_integration.cors,
    ]))
  }

  depends_on = [
    aws_api_gateway_integration.endpoints,
    aws_api_gateway_integration.cors,
    aws_api_gateway_gateway_response.cors,
  ]

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "main" {
  stage_name    = "dev"
  rest_api_id   = aws_api_gateway_rest_api.main.id
  deployment_id = aws_api_gateway_deployment.main.id

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_gateway.arn
    format = jsonencode({
      requestId      = "$context.requestId"
      ip             = "$context.identity.sourceIp"
      caller         = "$context.identity.caller"
      user           = "$context.identity.user"
      requestTime    = "$context.requestTime"
      httpMethod     = "$context.httpMethod"
      resourcePath   = "$context.resourcePath"
      status         = "$context.status"
      protocol       = "$context.protocol"
      responseLength = "$context.responseLength"
      errorMessage   = "$context.error.message"
      authorizerError = "$context.authorizer.error"
    })
  }

  tags = {
    Name = "${var.project_prefix}-api-dev"
  }
}

resource "aws_cloudwatch_log_group" "api_gateway" {
  name              = "/aws/apigateway/${var.project_prefix}-api"
  retention_in_days = 7
}

resource "aws_api_gateway_account" "main" {
  cloudwatch_role_arn = aws_iam_role.api_gateway_cloudwatch.arn
}

resource "aws_iam_role" "api_gateway_cloudwatch" {
  name = "${var.project_prefix}-apigw-cloudwatch-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "apigateway.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "api_gateway_cloudwatch" {
  role       = aws_iam_role.api_gateway_cloudwatch.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonAPIGatewayPushToCloudWatchLogs"
}
