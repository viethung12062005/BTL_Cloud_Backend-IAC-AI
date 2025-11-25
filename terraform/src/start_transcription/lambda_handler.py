import json
import boto3
import os
import re
import urllib.parse
import base64
import urllib3
import logging
import concurrent.futures
from datetime import datetime
from decimal import Decimal

logger = logging.getLogger()
logger.setLevel(logging.INFO)

transcribe = boto3.client('transcribe')
dynamodb = boto3.resource('dynamodb')
s3 = boto3.client('s3')
http = urllib3.PoolManager()

# --- HÀM FIX LỖI DECIMAL DYNAMODB ---
def convert_float_to_decimal(obj):
    if isinstance(obj, float):
        return Decimal(str(obj))
    elif isinstance(obj, dict):
        return {k: convert_float_to_decimal(v) for k, v in obj.items()}
    elif isinstance(obj, list):
        return [convert_float_to_decimal(i) for i in obj]
    return obj

# --- HÀM GỌI AZURE CUSTOM MODEL ---
def get_audio_arousal_from_azure(bucket, key):
    endpoint_url = os.environ.get('AZURE_ENDPOINT')
    api_key = os.environ.get('AZURE_API_KEY')
    
    try:
        # Đọc file từ S3 vào RAM
        s3_resp = s3.get_object(Bucket=bucket, Key=key)
        audio_b64 = base64.b64encode(s3_resp['Body'].read()).decode("utf-8")
        
        headers = {
            "Content-Type": "application/json",
            "Authorization": f"Bearer {api_key}",
            "azureml-model-deployment": "green"
        }
        payload = json.dumps({"data": audio_b64})

        # Gọi API (Timeout 3 phút)
        response = http.request('POST', endpoint_url, body=payload, headers=headers, timeout=180.0)
        
        if response.status == 200:
            result = json.loads(response.data.decode('utf-8'))
            if isinstance(result, str): result = json.loads(result)
            # Trả về dictionary chứa float
            return {"ArousalScore": float(result.get("arousal_raw", 0.0))}
            
        logger.error(f"Azure API Error: {response.status}")
        return {"ArousalScore": 0.0, "Error": "API Fail"}
    except Exception as e:
        logger.error(f"Azure Call Exception: {str(e)}")
        return {"ArousalScore": 0.0, "Error": str(e)}

def lambda_handler(event, context):
    table = dynamodb.Table(os.environ.get('DYNAMODB_TABLE'))
    bucket_transcript = os.environ.get('TRANSCRIPT_BUCKET')

    for record in event['Records']:
        try:
            body = json.loads(record['body'])
            if 'Event' in body and body['Event'] == 's3:TestEvent': continue

            s3_info = body['Records'][0]['s3']
            bucket_input = s3_info['bucket']['name']
            file_key = urllib.parse.unquote_plus(s3_info['object']['key'])
            
            # Tên file gốc: user3_17000_filename.mp3
            job_id_full = os.path.splitext(os.path.basename(file_key))[0]
            safe_job_name = re.sub(r'[^a-zA-Z0-9._-]', '_', job_id_full)

            # --- TÁCH USER ID ---
            try:
                user_id_extracted = safe_job_name.split('_')[0]
                if user_id_extracted == safe_job_name: user_id_extracted = "unknown"
            except: user_id_extracted = "unknown"

            logger.info(f"Processing Job: {safe_job_name} | User: {user_id_extracted}")

            # --- CHẠY SONG SONG ---
            with concurrent.futures.ThreadPoolExecutor() as executor:
                # Luồng 1: Gọi Azure
                f_arousal = executor.submit(get_audio_arousal_from_azure, bucket_input, file_key)
                
                # Luồng 2: Gọi AWS Transcribe
                def start_transcribe():
                    try:
                        transcribe.start_transcription_job(
                            TranscriptionJobName=safe_job_name,
                            Media={'MediaFileUri': f's3://{bucket_input}/{file_key}'},
                            MediaFormat=file_key.split('.')[-1].lower(),
                            IdentifyLanguage=True,
                            # LanguageOptions=['vi-VN', 'en-US'],
                            OutputBucketName=bucket_transcript,
                            OutputKey=f"transcripts/{safe_job_name}.json"
                        )
                    except transcribe.exceptions.ConflictException: pass
                f_transcribe = executor.submit(start_transcribe)
                
                arousal_res_float = f_arousal.result()
                f_transcribe.result()

            # --- FIX DECIMAL & LƯU DB ---
            # Chuyển float thành Decimal trước khi lưu
            arousal_res_decimal = convert_float_to_decimal(arousal_res_float)

            try:
                table.update_item(
                    Key={'JobId': safe_job_name},
                    UpdateExpression="SET RawAudio=:a, CreatedAt=:t, #s=:full, UserID=:uid",
                    ConditionExpression="attribute_exists(RawText)",
                    ExpressionAttributeNames={'#s': 'Status'},
                    ExpressionAttributeValues={
                        ':a': arousal_res_decimal,
                        ':t': datetime.utcnow().isoformat(),
                        ':full': 'FULL_DATA_READY',
                        ':uid': user_id_extracted
                    }
                )
                logger.info("Lambda 1: Detected RawText exists -> Status SET TO FULL_DATA_READY")

            except ClientError as e:
                if e.response['Error']['Code'] == 'ConditionalCheckFailedException':
                    table.update_item(
                        Key={'JobId': safe_job_name},
                        UpdateExpression="SET RawAudio=:a, CreatedAt=:t, #s=:proc, UserID=:uid",
                        ExpressionAttributeNames={'#s': 'Status'},
                        ExpressionAttributeValues={
                            ':a': arousal_res_decimal,
                            ':t': datetime.utcnow().isoformat(),
                            ':proc': 'PROCESSING',
                            ':uid': user_id_extracted
                        }
                    )
                    logger.info("Lambda 1: RawText missing -> Status SET TO PROCESSING")
                else:
                    raise e
            
            logger.info("DB Updated Successfully")

        except Exception as e:
            logger.error(f"CRITICAL ERROR: {str(e)}")
            
    return {'statusCode': 200}