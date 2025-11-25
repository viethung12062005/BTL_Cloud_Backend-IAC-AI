import json
import boto3
import os
import math
from decimal import Decimal
from boto3.dynamodb.conditions import Key

dynamodb = boto3.resource('dynamodb')
s3_client = boto3.client('s3')

# --- TỪ ĐIỂN CẢM XÚC ---
ANGLE_DICT = {
    "HẠNH PHÚC (Happy)": (0, 45),       "HÀO HỨNG (Excited)": (45, 90),
    "TỨC GIẬN (Angry)": (90, 135),      "CĂNG THẲNG (Stressed)": (135, 180),
    "BUỒN BÃ (Sad)": (180, 225),        "CHÁN NẢN (Depressed)": (225, 270),
    "BÌNH YÊN (Serene)": (270, 315),    "THƯ GIÃN (Relaxed)": (315, 360)
}

class DecimalEncoder(json.JSONEncoder):
    def default(self, obj):
        if isinstance(obj, Decimal): return float(obj)
        return super(DecimalEncoder, self).default(obj)

# --- LOGIC FUSION ---
def compute_emotion_fusion(text_data, audio_data):
    conf = text_data.get('Confidence', {})
    valence = float(conf.get('positive', 0)) - float(conf.get('negative', 0))
    
    arousal_raw = float(audio_data.get('ArousalScore', 0))
    arousal = (arousal_raw * 2) - 1 

    radius = math.sqrt(valence**2 + arousal**2)
    if radius < 0.1: return "TRUNG TÍNH (Neutral)", valence, arousal

    angle = math.degrees(math.atan2(arousal, valence)) % 360
    label = "Unknown"
    for l, r in ANGLE_DICT.items():
        if r[0] <= angle < r[1]:
            label = l; break
    return label, valence, arousal

def generate_presigned_url(job_id):
    bucket = os.environ.get('INPUT_BUCKET')
    key = f"{job_id}.mp3"
    try:
        return s3_client.generate_presigned_url('get_object', Params={'Bucket': bucket, 'Key': key}, ExpiresIn=3600)
    except: return None

def lambda_handler(event, context):
    table = dynamodb.Table(os.environ.get('DYNAMODB_TABLE'))
    params = event.get('queryStringParameters') or {}
    headers = {"Access-Control-Allow-Origin": "*", "Content-Type": "application/json"}

    # CASE 1: GET ONE BY JOBID
    if 'jobId' in params:
        job_id = params['jobId']
        response = table.get_item(Key={'JobId': job_id})
        item = response.get('Item')
        
        if not item: return {'statusCode': 404, 'headers': headers, 'body': json.dumps({'error': 'Not Found'})}
        
        if item.get('Status') == 'FULL_DATA_READY':
            lbl, val, aro = compute_emotion_fusion(item.get('RawText',{}), item.get('RawAudio',{}))
            item.update({'FinalEmotion': lbl, 'Valence': val, 'Arousal': aro, 'AudioUrl': generate_presigned_url(job_id)})
        
        return {'statusCode': 200, 'headers': headers, 'body': json.dumps(item, cls=DecimalEncoder)}

    # CASE 2: GET LIST BY USERID (DASHBOARD)
    elif 'userId' in params:
        user_id = params['userId']
        limit = int(params.get('limit', 5))
        next_token = params.get('nextToken')

        query_kwargs = {
            'IndexName': 'UserID-CreatedAt-Index', # Query vào GSI
            'KeyConditionExpression': Key('UserID').eq(user_id),
            'ScanIndexForward': False,
            'Limit': limit
        }
        if next_token:
            try: query_kwargs['ExclusiveStartKey'] = json.loads(next_token)
            except: pass

        try:
            response = table.query(**query_kwargs)
            items = response.get('Items', [])
            results = []
            for item in items:
                if item.get('Status') == 'FULL_DATA_READY':
                    lbl, val, aro = compute_emotion_fusion(item.get('RawText',{}), item.get('RawAudio',{}))
                    results.append({
                        'JobId': item['JobId'], 'Timestamp': item.get('CreatedAt'),
                        'FinalEmotion': lbl, 'Valence': val, 'Arousal': aro, 'Status': 'COMPLETED'
                    })
                else:
                    results.append({'JobId': item['JobId'], 'Timestamp': item.get('CreatedAt'), 'Status': 'PROCESSING'})

            next_key = json.dumps(response.get('LastEvaluatedKey'), cls=DecimalEncoder) if response.get('LastEvaluatedKey') else None
            return {'statusCode': 200, 'headers': headers, 'body': json.dumps({'items': results, 'nextToken': next_key}, cls=DecimalEncoder)}
        except Exception as e:
            return {'statusCode': 500, 'headers': headers, 'body': json.dumps({'error': str(e)})}

    return {'statusCode': 400, 'headers': headers, 'body': json.dumps({'error': 'Missing params'})}