import json
import os
import boto3

dynamodb = boto3.resource("dynamodb")
table = dynamodb.Table(os.environ["ACCOUNTS_TABLE"])

HEADERS = {
    "Content-Type": "application/json",
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "Content-Type,Authorization",
}


def lambda_handler(event, context):
    user_id = event["requestContext"]["authorizer"]["claims"]["sub"]

    response = table.get_item(Key={"userId": user_id})
    item = response.get("Item")

    if not item:
        # First access: create account with initial balance
        table.put_item(Item={"userId": user_id, "balance": 1000})
        return {"statusCode": 200, "headers": HEADERS, "body": json.dumps({"balance": 1000})}

    return {
        "statusCode": 200,
        "headers": HEADERS,
        "body": json.dumps({"balance": float(item["balance"])}),
    }
