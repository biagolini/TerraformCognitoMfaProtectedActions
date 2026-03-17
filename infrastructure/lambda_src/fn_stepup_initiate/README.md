# fn_stepup_initiate

## Role in the stack

This is **step 2** of the transfer flow - the **MFA code request** Lambda. After a pending transfer is created by `fn_transfer`, this function triggers Cognito to send a verification code to the user's email. It acts as the bridge between "I want to transfer" and "prove it's really you".

## How it works

1. **Identify the user** - Extracts the user's `sub` from the JWT claims.

2. **Parse input** - Reads `transferId` and `accessToken` from the request body. Both are required.

3. **Validate the transfer** - Looks up the transfer in the `PENDING_TRANSFERS_TABLE` and checks three conditions:
   - The transfer exists
   - It belongs to the requesting user (`userId` match)
   - Its status is `"PENDING"`

   If any of these fail, a 404 is returned.

4. **Send the verification code** - Calls Cognito's `get_user_attribute_verification_code` API with the user's access token and `AttributeName="email"`. This makes Cognito send a one-time code to the user's registered email address.

   > **Why `accessToken` is needed in the body:** The JWT in the `Authorization` header is an **ID token** used by API Gateway for authentication. But Cognito's `get_user_attribute_verification_code` API requires an **access token**, which is a different token. The frontend must send this separately in the request body.

5. **Return confirmation** - Responds with a message indicating the code was sent.

## Environment variables

| Variable | Description |
|---|---|
| `PENDING_TRANSFERS_TABLE` | DynamoDB table that stores pending transfers |

## Request / Response

**Request body:**
```json
{
  "transferId": "uuid-from-transfer-step",
  "accessToken": "cognito-access-token"
}
```

**Response (200):**
```json
{
  "message": "Verification code sent to email"
}
```

The user then checks their email for the code and submits it to `fn_stepup_verify`.
