import json
import os
import uuid
import time
import boto3
from decimal import Decimal

dynamodb = boto3.resource("dynamodb")
accounts_table = dynamodb.Table(os.environ["ACCOUNTS_TABLE"])
transfers_table = dynamodb.Table(os.environ["PENDING_TRANSFERS_TABLE"])
cognito = boto3.client("cognito-idp")

USER_POOL_ID = os.environ["USER_POOL_ID"]

HEADERS = {
    "Content-Type": "application/json",
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "Content-Type,Authorization",
}


def get_user_sub_by_email(email):
    resp = cognito.list_users(
        UserPoolId=USER_POOL_ID,
        Filter=f'email = "{email}"',
        Limit=1,
    )
    users = resp.get("Users", [])
    if not users:
        return None
    for attr in users[0]["Attributes"]:
        if attr["Name"] == "sub":
            return attr["Value"]
    return None


def lambda_handler(event, context):
    user_id = event["requestContext"]["authorizer"]["claims"]["sub"]
    body = json.loads(event.get("body", "{}"))
    amount = body.get("amount")
    recipient_email = body.get("recipientEmail")

    if not amount or amount <= 0:
        return {"statusCode": 400, "headers": HEADERS, "body": json.dumps({"error": "Invalid amount"})}
    if not recipient_email:
        return {"statusCode": 400, "headers": HEADERS, "body": json.dumps({"error": "recipientEmail required"})}

    # Resolve recipient
    recipient_id = get_user_sub_by_email(recipient_email)
    if not recipient_id:
        return {"statusCode": 404, "headers": HEADERS, "body": json.dumps({"error": "Recipient not found"})}
    if recipient_id == user_id:
        return {"statusCode": 400, "headers": HEADERS, "body": json.dumps({"error": "Cannot transfer to yourself"})}

    # Check balance
    response = accounts_table.get_item(Key={"userId": user_id})
    item = response.get("Item")
    if not item:
        return {"statusCode": 404, "headers": HEADERS, "body": json.dumps({"error": "Account not found"})}

    if float(item["balance"]) < amount:
        return {"statusCode": 400, "headers": HEADERS, "body": json.dumps({"error": "Insufficient balance"})}

    # Create pending transfer
    transfer_id = str(uuid.uuid4())
    transfers_table.put_item(Item={
        "transferId": transfer_id,
        "userId": user_id,
        "recipientId": recipient_id,
        "recipientEmail": recipient_email,
        "amount": Decimal(str(amount)),
        "status": "PENDING",
        "createdAt": int(time.time()),
    })

    return {
        "statusCode": 200,
        "headers": HEADERS,
        "body": json.dumps({"transferId": transfer_id, "stepUpRequired": True, "recipientEmail": recipient_email}),
    }
