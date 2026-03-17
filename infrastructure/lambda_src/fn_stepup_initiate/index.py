import json
import os
import boto3

dynamodb = boto3.resource("dynamodb")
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

    if not transfer_id or not access_token:
        return {"statusCode": 400, "headers": HEADERS, "body": json.dumps({"error": "transferId and accessToken required"})}

    # Validate transfer belongs to user
    response = transfers_table.get_item(Key={"transferId": transfer_id})
    item = response.get("Item")
    if not item or item["userId"] != user_id or item["status"] != "PENDING":
        return {"statusCode": 404, "headers": HEADERS, "body": json.dumps({"error": "Transfer not found"})}

    # Send verification code via Cognito
    cognito.get_user_attribute_verification_code(
        AccessToken=access_token,
        AttributeName="email",
    )

    return {
        "statusCode": 200,
        "headers": HEADERS,
        "body": json.dumps({"message": "Verification code sent to email"}),
    }
