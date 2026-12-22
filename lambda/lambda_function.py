import json
import os
from datetime import datetime

def lambda_handler(event, context):
    table_name = os.environ.get('TABLE_NAME', 'Fabri-DynamoTable')
    
    response_body = {
        "status": "success",
        "message": "Hola desde la funcion Fabri-Lambda-Function!",
        "architecture": {
            "vpc": "Fabri-VPC",
            "database_prep": "Fabri-RDS-SUBNET-GROUP listo para MySQL",
            "dynamo_table": table_name,
            "runtime": "Python 3.11"
        },
        "timestamp": datetime.utcnow().isoformat() + "Z"
    }
    
    return {
        "statusCode": 200,
        "headers": {
            "Content-Type": "application/json",
            "Access-Control-Allow-Origin": "*"
        },
        "body": json.dumps(response_body, indent=2)
    }
