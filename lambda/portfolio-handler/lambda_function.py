import json
import uuid
from datetime import datetime, timezone

import boto3

table = boto3.resource("dynamodb").Table("eg-portfolio-visits")

VALID_TYPES = ("view", "download")


def respond(status, payload):
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(payload),
    }


def add_item(body):
    try:
        data = json.loads(body or "")
    except ValueError:
        return respond(400, {"message": "Body must be valid JSON."})

    item_type = data.get("type") if isinstance(data, dict) else None
    if item_type not in VALID_TYPES:
        return respond(400, {"message": 'Invalid type. Must be "view" or "download".'})

    # Save only fields we set ourselves, never what the caller sent.
    item = {
        "id": str(uuid.uuid4()),
        "type": item_type,
        "date": datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S"),
    }
    table.put_item(Item=item)
    return respond(200, {"message": f"Item added successfully as {item_type}!", "key": item["id"]})


def scan_items():
    # "type" and "date" are DynamoDB reserved words, hence the aliases.
    options = {
        "ProjectionExpression": "#t, #d",
        "ExpressionAttributeNames": {"#t": "type", "#d": "date"},
    }
    while True:
        page = table.scan(**options)
        yield from page["Items"]
        if "LastEvaluatedKey" not in page:
            return
        options["ExclusiveStartKey"] = page["LastEvaluatedKey"]


def get_totals():
    current_month = datetime.now(timezone.utc).strftime("%Y-%m")
    totals = {"total_views": 0, "total_downloads": 0, "current_month_views": 0}
    for item in scan_items():
        if item.get("type") == "view":
            totals["total_views"] += 1
            if item.get("date", "").startswith(current_month):
                totals["current_month_views"] += 1
        elif item.get("type") == "download":
            totals["total_downloads"] += 1
    return respond(200, totals)


def lambda_handler(event, context):
    method = event.get("httpMethod")
    if method == "GET":
        return get_totals()
    if method == "POST":
        return add_item(event.get("body"))
    return respond(405, {"message": "Method not allowed."})
