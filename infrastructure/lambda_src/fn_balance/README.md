# fn_balance

## Role in the stack

This is the **balance inquiry** Lambda. It is the simplest function in the stack and does **not** require MFA. It sits behind an API Gateway route that only needs a valid Cognito JWT token to be called.

## How it works

1. **Identify the user** - The authenticated user's `sub` (unique Cognito identifier) is extracted from the JWT claims that API Gateway passes in `event["requestContext"]["authorizer"]["claims"]["sub"]`.

2. **Look up the account** - It queries the DynamoDB `ACCOUNTS_TABLE` using the `userId` as the partition key.

3. **Auto-create on first access** - If no record is found for that user, the function creates a new account with an initial balance of **1000** (simulating a welcome bonus / seed money for the POC). This means any authenticated user automatically gets an account the first time they check their balance.

4. **Return the balance** - The current balance is returned as JSON in the response body.

## Environment variables

| Variable | Description |
|---|---|
| `ACCOUNTS_TABLE` | Name of the DynamoDB table that stores user accounts and balances |

## Request / Response

**Request:** `GET` (no body required) - The user is identified entirely through the JWT token.

**Response (200):**
```json
{ "balance": 1000.0 }
```
