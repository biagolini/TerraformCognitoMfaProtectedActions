"""
Seed script: populates DynamoDB accounts table with initial balances.
Resolves Cognito user sub from email, then inserts into DynamoDB.

Usage: python seed_data.py

Before running, copy .env.example to .env and fill with your values.
You can get the values from: terraform output seed_data_env
"""

import os
from dotenv import load_dotenv
import boto3

load_dotenv()

REGION = os.getenv("REGION")
PROFILE = os.getenv("AWS_PROFILE")
ACCOUNTS_TABLE = os.getenv("ACCOUNTS_TABLE")
USER_POOL_ID = os.getenv("USER_POOL_ID")

KNOWN_KEYS = {"REGION", "AWS_PROFILE", "ACCOUNTS_TABLE", "USER_POOL_ID"}

# Parse emails and balances from .env (any key containing @ is treated as email=balance)
users = {}
with open(os.path.join(os.path.dirname(__file__), ".env")) as f:
    for line in f:
        line = line.strip()
        if "=" in line and not line.startswith("#"):
            key, val = line.split("=", 1)
            if key not in KNOWN_KEYS and "@" in key:
                users[key] = int(val)

session = boto3.Session(profile_name=PROFILE, region_name=REGION)
cognito = session.client("cognito-idp")
table = session.resource("dynamodb").Table(ACCOUNTS_TABLE)


def get_sub(email):
    resp = cognito.list_users(UserPoolId=USER_POOL_ID, Filter=f'email = "{email}"', Limit=1)
    for user in resp.get("Users", []):
        for attr in user["Attributes"]:
            if attr["Name"] == "sub":
                return attr["Value"]
    return None


for email, balance in users.items():
    sub = get_sub(email)
    if not sub:
        print(f"[SKIP] {email} — user not found in Cognito")
        continue
    table.put_item(Item={"userId": sub, "balance": balance})
    print(f"[OK] {email} ({sub}) -> balance={balance}")
