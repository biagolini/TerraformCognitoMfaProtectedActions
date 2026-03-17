# fn_stepup_verify

## Role in the stack

This is **step 3** (final step) of the transfer flow - the **MFA verification and execution** Lambda. It receives the verification code the user got by email, validates it through Cognito, and only then actually executes the money transfer. This is the function that enforces the MFA protection on sensitive operations.

## How it works

1. **Identify the user** - Extracts the user's `sub` from the JWT claims.

2. **Parse input** - Reads `transferId`, `code` (the MFA code from the email), and `accessToken` from the request body. All three are required.

3. **Validate the transfer** - Looks up the transfer in the `PENDING_TRANSFERS_TABLE` and checks that it exists, belongs to the user, and is still `"PENDING"`.

4. **Verify the MFA code** - Calls Cognito's `verify_user_attribute` API with the access token, `AttributeName="email"`, and the code the user provided. If the code is wrong, Cognito raises a `CodeMismatchException` and the function returns a 400 error.

5. **Execute the transfer** (only after MFA passes):
   - **Debit the sender** - Uses a DynamoDB `UpdateExpression` to subtract the amount from the sender's balance.
   - **Credit the recipient** - If the recipient already has an account, adds the amount to their balance. If not, creates a new account with the transfer amount as the initial balance.
   - **Mark the transfer as completed** - Updates the transfer status from `"PENDING"` to `"COMPLETED"`.

6. **Return the result** - Responds with a confirmation message and the sender's new balance.

## Environment variables

| Variable | Description |
|---|---|
| `ACCOUNTS_TABLE` | DynamoDB table with user accounts/balances |
| `PENDING_TRANSFERS_TABLE` | DynamoDB table that stores pending transfers |

## Request / Response

**Request body:**
```json
{
  "transferId": "uuid-from-transfer-step",
  "code": "123456",
  "accessToken": "cognito-access-token"
}
```

**Response (200):**
```json
{
  "message": "Transfer confirmed",
  "newBalance": 900.0
}
```

**Response (400 - wrong code):**
```json
{
  "error": "Invalid code"
}
```
