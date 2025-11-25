import json
import boto3
import os
import re
import urllib.parse
import logging
from azure.core.credentials import AzureKeyCredential
from azure.ai.textanalytics import TextAnalyticsClient
from botocore.exceptions import ClientError
from decimal import Decimal # <--- 1. Import cái này

logger = logging.getLogger()
logger.setLevel(logging.INFO)

s3 = boto3.client('s3')
dynamodb = boto3.resource('dynamodb')
secrets_client = boto3.client('secretsmanager')

# --- 2. HÀM HỖ TRỢ: CHUYỂN FLOAT SANG DECIMAL ---
def convert_float_to_decimal(obj):
    if isinstance(obj, float):
        return Decimal(str(obj))
    elif isinstance(obj, dict):
        return {k: convert_float_to_decimal(v) for k, v in obj.items()}
    elif isinstance(obj, list):
        return [convert_float_to_decimal(i) for i in obj]
    return obj

def get_azure_credentials():
    endpoint = os.environ.get('AZURE_SENTIMENT_ENDPOINT')
    key = os.environ.get('AZURE_SENTIMENT_KEY')
    secret_name = os.environ.get('SECRET_NAME')

    if secret_name:
        try:
            response = secrets_client.get_secret_value(SecretId=secret_name)
            if 'SecretString' in response:
                secret = json.loads(response['SecretString'])
                return endpoint, secret.get('AZURE_SENTIMENT_KEY', key)
        except ClientError as e:
            logger.warning(f"Không lấy được Secret: {e}")

    return endpoint, key

# Init Client
ENDPOINT, KEY = get_azure_credentials()
credential = AzureKeyCredential(KEY) if KEY else None
text_analytics_client = TextAnalyticsClient(endpoint=ENDPOINT, credential=credential) if ENDPOINT and KEY else None

def lambda_handler(event, context):
    table = dynamodb.Table(os.environ.get('DYNAMODB_TABLE'))

    if not text_analytics_client:
        return {'statusCode': 500, 'body': 'Missing Config'}

    for record in event['Records']:
        try:
            # Parse S3
            s3_data = record['s3']
            bucket_name = s3_data['bucket']['name']
            file_key = urllib.parse.unquote_plus(s3_data['object']['key'])
            
            # JobID Logic
            base_name = os.path.basename(file_key).replace('.json', '')
            safe_job_name = re.sub(r'[^a-zA-Z0-9._-]', '_', base_name)
            
            # Read Transcript
            obj = s3.get_object(Bucket=bucket_name, Key=file_key)
            content = json.loads(obj['Body'].read())
            
            try:
                transcript_text = content['results']['transcripts'][0]['transcript']
            except (KeyError, IndexError):
                transcript_text = ""

            # Call Azure
            sent_res = {}
            if transcript_text:
                response = text_analytics_client.analyze_sentiment([transcript_text])[0]
                
                # Dữ liệu này chứa float (0.98, 0.01...) -> Cần convert
                sent_res = {
                    "Sentiment": response.sentiment,
                    "Confidence": {
                        "positive": response.confidence_scores.positive,
                        "neutral": response.confidence_scores.neutral,
                        "negative": response.confidence_scores.negative
                    }
                }
            else:
                sent_res = {"Sentiment": "unknown", "Error": "Empty Transcript"}

            # --- 3. SỬA LỖI Ở ĐÂY: CONVERT TRƯỚC KHI UPDATE ---
            sent_res_decimal = convert_float_to_decimal(sent_res)

            logger.info(f"Updating DB for {safe_job_name}")
            
            try:
                table.update_item(
                    Key={'JobId': safe_job_name},
                    UpdateExpression="SET RawText=:s, Transcript=:tr, #st=:full",
                    ConditionExpression="attribute_exists(RawAudio)", # Chỉ thành công nếu L1 đã xong
                    ExpressionAttributeNames={'#st': 'Status'},
                    ExpressionAttributeValues={
                        ':s': sent_res_decimal,
                        ':tr': transcript_text,
                        ':full': 'FULL_DATA_READY'
                    }
                )
                logger.info("Lambda 2: Detected RawAudio exists -> Status SET TO FULL_DATA_READY")

            except ClientError as e:
                if e.response['Error']['Code'] == 'ConditionalCheckFailedException':
                    table.update_item(
                        Key={'JobId': safe_job_name},
                        UpdateExpression="SET RawText=:s, Transcript=:tr, #st=:proc",
                        ExpressionAttributeNames={'#st': 'Status'},
                        ExpressionAttributeValues={
                            ':s': sent_res_decimal,
                            ':tr': transcript_text,
                            ':proc': 'PROCESSING'
                        }
                    )
                    logger.info("Lambda 2: RawAudio missing -> Status SET TO PROCESSING")
                else:
                    raise e

        except Exception as e:
            logger.error(f"Error processing {file_key}: {str(e)}")

    return {'statusCode': 200, 'body': 'Completed'}