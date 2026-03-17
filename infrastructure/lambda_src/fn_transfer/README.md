# fn_transfer

## Role in the stack

This is **step 1** of the transfer flow - the **transfer request** Lambda. It validates the transfer parameters, checks the sender's balance, resolves the recipient, and creates a **pending transfer** record. It does **not** move any money yet; the actual debit/credit only happens after MFA verification (handled by `fn_stepup_verify`).

## How it works

1. **Identify the sender** - Extracts the user's `sub` from the JWT claims.

2. **Parse and validate input** - Reads `amount` and `recipientEmail` from the request body. Rejects invalid amounts (missing or <= 0) and missing recipient emails.

3. **Resolve the recipient** - Uses the helper function `get_user_sub_by_email` which calls Cognito's `list_users` API to find a user by email. If no user is found, it returns a 404. It also prevents self-transfers.

4. **Check balance** - Looks up the sender's account in the `ACCOUNTS_TABLE` and verifies they have enough funds.

5. **Create a pending transfer** - Generates a UUID for the transfer and writes a record to the `PENDING_TRANSFERS_TABLE` with:
   - `transferId` - unique identifier
   - `userId` - the sender
   - `recipientId` - the resolved recipient `sub`
   - `recipientEmail` - for reference
   - `amount` - stored as `Decimal` (DynamoDB best practice for numbers)
   - `status` - set to `"PENDING"`
   - `createdAt` - Unix timestamp

6. **Signal that MFA is required** - The response includes `stepUpRequired: true`, telling the frontend that the user must complete the step-up authentication flow before the transfer is executed.

## Environment variables

| Variable | Description |
|---|---|
| `ACCOUNTS_TABLE` | DynamoDB table with user accounts/balances |
| `PENDING_TRANSFERS_TABLE` | DynamoDB table that stores pending transfers |
| `USER_POOL_ID` | Cognito User Pool ID, used to look up recipients by email |

## Request / Response

**Request body:**
```json
{
  "amount": 100,
  "recipientEmail": "recipient@example.com"
}
```

**Response (200):**
```json
{
  "transferId": "uuid-here",
  "stepUpRequired": true,
  "recipientEmail": "recipient@example.com"
}
```

The frontend uses the returned `transferId` in the next steps (`fn_stepup_initiate` and `fn_stepup_verify`).
