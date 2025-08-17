import boto3
import json
import os
import time

sqs_queue_url = os.environ.get("SQS_QUEUE_URL")
aws_region = os.environ.get("AWS_REGION")
# Get expected ID from environment variables passed from the previous step
expected_video_id = os.environ.get("EXPECTED_VIDEO_ID")
expected_correlation_id = os.environ.get("EXPECTED_CORRELATION_ID")

if not sqs_queue_url or not aws_region or not expected_video_id or not expected_correlation_id:
    print("Error: Missing required environment variables for SQS verification.")
    exit(1)

sqs_client = boto3.client('sqs', region_name=aws_region)

message_found = False
print(f"Polling SQS queue: {sqs_queue_url} for videoId: {expected_video_id} and correlationId: {expected_correlation_id}")

for i in range(10): # Max 10 attempts
    response = sqs_client.receive_message(
        QueueUrl=sqs_queue_url,
        MaxNumberOfMessages=1,
        WaitTimeSeconds=5,
        VisibilityTimeout=30
    )

    if 'Messages' in response:
        for message in response['Messages']:
            try:
                
                body = json.loads(message['Body'])
                event_detail_from_sqs = body['detail']

                if event_detail_from_sqs.get('videoId') == expected_video_id and \
                   event_detail_from_sqs.get('correlationId') == expected_correlation_id and \
                   body.get('detail-type') == 'VideoReadyNotification V1' and \
                   body.get('source') == 'com.kiran.media':

                    print(f"SUCCESS: Found expected event in SQS queue.")
                    # Delete the message after successful verification
                    sqs_client.delete_message(
                        QueueUrl=sqs_queue_url,
                        ReceiptHandle=message['ReceiptHandle']
                    )
                    message_found = True
                    break
                else:
                    print(f"WARNING: Received unexpected message (will delete). Body: {message['Body']}")
                    sqs_client.delete_message(
                        QueueUrl=sqs_queue_url,
                        ReceiptHandle=message['ReceiptHandle']
                    )
            except json.JSONDecodeError as e:
                print(f"WARNING: Received malformed JSON message (will delete). Error: {e}. Body: {message['Body']}")
                sqs_client.delete_message(
                    QueueUrl=sqs_queue_url,
                    ReceiptHandle=message['ReceiptHandle']
                )
            except Exception as e:
                print(f"ERROR: Unexpected error processing message: {e}. Message body was: {message.get('Body', 'N/A')}")
                sqs_client.delete_message(
                    QueueUrl=sqs_queue_url,
                    ReceiptHandle=message['ReceiptHandle']
                )
        if message_found:
            break
    else:
        print("No messages received, retrying...")
    time.sleep(1)

if not message_found:
    print(f"ERROR: Did not find expected event with videoId '{expected_video_id}' and correlationId '{expected_correlation_id}' in SQS queue within timeout.")
    exit(1)