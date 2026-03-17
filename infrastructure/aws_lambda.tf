# ============================================================================
# Lambda Functions - Step-Up Auth POC
# ============================================================================

locals {
  lambdas_config = {
    balance = {
      name_key    = "fn-balance"
      description = "Returns user balance from DynamoDB"
      handler     = "index.lambda_handler"
      code_path   = "lambda_src/fn_balance"
      environment_variables = {
        ACCOUNTS_TABLE = aws_dynamodb_table.accounts.name
      }
    }
    transfer = {
      name_key    = "fn-transfer"
      description = "Creates pending transfer after balance check"
      handler     = "index.lambda_handler"
      code_path   = "lambda_src/fn_transfer"
      environment_variables = {
        ACCOUNTS_TABLE          = aws_dynamodb_table.accounts.name
        PENDING_TRANSFERS_TABLE = aws_dynamodb_table.pending_transfers.name
        USER_POOL_ID            = aws_cognito_user_pool.main.id
      }
    }
    stepup_initiate = {
      name_key    = "fn-stepup-initiate"
      description = "Sends MFA code via Cognito email verification"
      handler     = "index.lambda_handler"
      code_path   = "lambda_src/fn_stepup_initiate"
      environment_variables = {
        PENDING_TRANSFERS_TABLE = aws_dynamodb_table.pending_transfers.name
      }
    }
    stepup_verify = {
      name_key    = "fn-stepup-verify"
      description = "Validates MFA code and executes transfer"
      handler     = "index.lambda_handler"
      code_path   = "lambda_src/fn_stepup_verify"
      environment_variables = {
        ACCOUNTS_TABLE          = aws_dynamodb_table.accounts.name
        PENDING_TRANSFERS_TABLE = aws_dynamodb_table.pending_transfers.name
      }
    }
  }
}

# ============================================================================
# ZIP packages
# ============================================================================

data "archive_file" "lambda_zip" {
  for_each = local.lambdas_config

  type        = "zip"
  source_dir  = "${path.module}/${each.value.code_path}"
  output_path = "${path.module}/.terraform/lambda_packages/${each.key}.zip"
  excludes    = ["examples"]
}

# ============================================================================
# IAM Role (shared)
# ============================================================================

resource "aws_iam_role" "lambda" {
  name = "${var.project_prefix}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })

  tags = { Name = "${var.project_prefix}-lambda-role" }
}

resource "aws_iam_role_policy_attachment" "lambda_basic" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "lambda_dynamodb" {
  name = "dynamodb-access"
  role = aws_iam_role.lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:GetItem",
          "dynamodb:PutItem",
          "dynamodb:UpdateItem",
          "dynamodb:Query"
        ]
        Resource = [
          aws_dynamodb_table.accounts.arn,
          aws_dynamodb_table.pending_transfers.arn
        ]
      },
      {
        Effect   = "Allow"
        Action   = ["cognito-idp:ListUsers"]
        Resource = [aws_cognito_user_pool.main.arn]
      }
    ]
  })
}

# ============================================================================
# Lambda Functions
# ============================================================================

resource "aws_lambda_function" "functions" {
  for_each = local.lambdas_config

  function_name = "${var.project_prefix}-${each.value.name_key}"
  description   = each.value.description
  role          = aws_iam_role.lambda.arn
  handler       = each.value.handler
  runtime       = "python3.13"
  memory_size   = 128
  timeout       = 30

  filename         = data.archive_file.lambda_zip[each.key].output_path
  source_code_hash = data.archive_file.lambda_zip[each.key].output_base64sha256

  environment {
    variables = each.value.environment_variables
  }

  tags = { Name = "${var.project_prefix}-${each.value.name_key}" }
}

# ============================================================================
# CloudWatch Log Groups (7 days retention)
# ============================================================================

resource "aws_cloudwatch_log_group" "lambda_logs" {
  for_each = local.lambdas_config

  name              = "/aws/lambda/${var.project_prefix}-${each.value.name_key}"
  retention_in_days = 7

  tags = { Name = "${var.project_prefix}-${each.value.name_key}-logs" }
}

# ============================================================================
# API Gateway invoke permissions
# ============================================================================

resource "aws_lambda_permission" "api_gateway" {
  for_each = local.lambdas_config

  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.functions[each.key].function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.main.execution_arn}/*/*"
}
