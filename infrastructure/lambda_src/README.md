# Lambda Source Code

This folder contains the Python source code for the four Lambda functions used in this POC, along with example test events in the `examples/` subfolder of each function.

## Test Events

The `examples/` folders contain JSON files that are automatically registered as Lambda test events via EventBridge Schemas (see `aws_lambda_test_events.tf`). You can use them to test each function directly from the AWS Console.

The example files use a placeholder `sub` value:

```json
"sub": "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
```

To make them work with your environment, replace it with a real Cognito user `sub`. You can find it by running:

```bash
# From the environments/dev directory
terraform state show 'module.main.aws_cognito_user.seed["user@example.com"]' | grep sub
```

Or directly in the AWS Console under **Cognito → User Pool → Users → select a user → User attributes → sub**.
