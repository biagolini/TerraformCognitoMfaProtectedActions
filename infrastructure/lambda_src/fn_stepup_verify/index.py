import json
import os
import boto3
from decimal import Decimal

dynamodb = boto3.resource("dynamodb")
accounts_table = dynamodb.Table(os.environ["ACCOUNTS_TABLE"])
transfers_table = dynamodb.Table(os.environ["PENDING_TRANSFERS_TABLE"])
cognito = boto3.client("cognito-idp")

HEADERS = {
    "Content-Type": "application/json",
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "Content-Type,Authorization",
}


def lambda_handler(event, context):
    user_id = event["requestContext"]["authorizer"]["claims"]["sub"]
    body = json.loads(event.get("body", "{}"))
    access_token = body.get("accessToken")
    transfer_id = body.get("transferId")
    code = body.get("code")

    if not transfer_id or not code or not access_token:
        return {"statusCode": 400, "headers": HEADERS, "body": json.dumps({"error": "transferId, code and accessToken required"})}

    # Validate transfer
    response = transfers_table.get_item(Key={"transferId": transfer_id})
    item = response.get("Item")
    if not item or item["userId"] != user_id or item["status"] != "PENDING":
        return {"statusCode": 404, "headers": HEADERS, "body": json.dumps({"error": "Transfer not found"})}

    # Verify MFA code via Cognito
    try:
        cognito.verify_user_attribute(
            AccessToken=access_token,
            AttributeName="email",
            Code=code,
        )
    except cognito.exceptions.CodeMismatchException:
        return {"statusCode": 400, "headers": HEADERS, "body": json.dumps({"error": "Invalid code"})}

    amount = item["amount"]
    recipient_id = item["recipientId"]

    # Debit sender
    accounts_table.update_item(
        Key={"userId": user_id},
        UpdateExpression="SET balance = balance - :amount",
        ExpressionAttributeValues={":amount": amount},
    )

    # Credit recipient (create account with amount if not exists)
    resp = accounts_table.get_item(Key={"userId": recipient_id})
    if resp.get("Item"):
        accounts_table.update_item(
            Key={"userId": recipient_id},
            UpdateExpression="SET balance = balance + :amount",
            ExpressionAttributeValues={":amount": amount},
        )
    else:
        accounts_table.put_item(Item={"userId": recipient_id, "balance": amount})

    # Mark transfer as completed
    transfers_table.update_item(
        Key={"transferId": transfer_id},
        UpdateExpression="SET #s = :status",
        ExpressionAttributeNames={"#s": "status"},
        ExpressionAttributeValues={":status": "COMPLETED"},
    )

    # Get new balance
    acc = accounts_table.get_item(Key={"userId": user_id})
    new_balance = float(acc["Item"]["balance"])

    return {
        "statusCode": 200,
        "headers": HEADERS,
        "body": json.dumps({"message": "Transfer confirmed", "newBalance": new_balance}),
    }
