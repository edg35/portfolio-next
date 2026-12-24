import json
import boto3
import uuid
from datetime import datetime
from boto3.dynamodb.conditions import Key, Attr

dynamodb = boto3.resource('dynamodb')
table = dynamodb.Table('eg-portfolio-visits')

def lambda_handler(event, context):
    # Handle preflight requests
    if event['httpMethod'] == 'OPTIONS':
        return {
            'statusCode': 200,
            'headers': {
                'Access-Control-Allow-Origin': '*',
                'Access-Control-Allow-Methods': 'OPTIONS,GET,POST',
                'Access-Control-Allow-Headers': 'Content-Type',
            },
            'body': ''
        }
    
    if event['httpMethod'] == 'POST':
        # Parse the incoming item from the request body
        item = json.loads(event['body'])
        
        # Generate a unique key for each item
        unique_key = str(uuid.uuid4())
        item['id'] = unique_key
        
        # Check if 'type' is present in the incoming data
        item_type = item.get('type')
        
        # Process based on the 'type'
        if item_type == 'view':
            # Add 'type' and 'date' attributes for a view action
            item['type'] = 'view'
            item['date'] = datetime.utcnow().strftime('%Y-%m-%d %H:%M:%S')
        
        elif item_type == 'download':
            # Only add 'type' for a download action
            item['type'] = 'download'
        
        else:
            # Return an error if type is not 'view' or 'download'
            return {
                'statusCode': 400,
                'headers': {
                    'Access-Control-Allow-Origin': '*'
                },
                'body': json.dumps({'message': 'Invalid type. Must be "view" or "download".'})
            }
        
        # Insert the item into the DynamoDB table
        table.put_item(Item=item)
        return {
            'statusCode': 200,
            'headers': {
                'Access-Control-Allow-Origin': '*'
            },
            'body': json.dumps({
                'message': f'Item added successfully as {item_type}!',
                'key': unique_key  # Return the generated unique key in the response
            })
        }
    
    elif event['httpMethod'] == 'GET':
        # Calculate totals and monthly views for the current month
        total_views = 0
        total_downloads = 0
        current_month_views = 0

        # Get the current month and year
        current_month = datetime.utcnow().strftime('%Y-%m')

        # Scan the table and filter items based on the type
        response = table.scan()
        items = response['Items']
        
        for item in items:
            if item['type'] == 'view':
                total_views += 1
                # Check if the view is from the current month
                if 'date' in item and item['date'].startswith(current_month):
                    current_month_views += 1
            elif item['type'] == 'download':
                total_downloads += 1
        
        # Prepare the response payload
        payload = {
            'total_views': total_views,
            'total_downloads': total_downloads,
            'current_month_views': current_month_views
        }

        return {
            'statusCode': 200,
            'headers': {
                'Access-Control-Allow-Origin': '*'
            },
            'body': json.dumps(payload)
        }
