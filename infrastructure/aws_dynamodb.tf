# ============================================================================
# DynamoDB Tables
# ============================================================================

resource "aws_dynamodb_table" "accounts" {
  name         = "${var.project_prefix}-accounts"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "userId"

  attribute {
    name = "userId"
    type = "S"
  }

  tags = { Name = "${var.project_prefix}-accounts" }
}

resource "aws_dynamodb_table" "pending_transfers" {
  name         = "${var.project_prefix}-pending-transfers"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "transferId"

  attribute {
    name = "transferId"
    type = "S"
  }

  tags = { Name = "${var.project_prefix}-pending-transfers" }
}
