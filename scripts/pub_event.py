import boto3
import json
import os
import time

# Retrieve environment variables set by GitHub Actions
event_bus_name = os.environ.get("EVENT_BUS_NAME")
aws_region = os.environ.get("AWS_REGION")

if not event_bus_name or not aws_region:
    print("Error: EVENT_BUS_NAME or AWS_REGION environment variables not set.")
    exit(1)

events_client = boto3.client('events', region_name=aws_region)

event_detail = {
    "videoId": f"test-video-{int(time.time())}", # Use timestamp for uniqueness
    "processingStatus": "READY",
    "timestamp": "2025-07-12T10:30:00Z",
    "metadata": {
      "userId": "ci-cd-user",
      "cameraType": "AutomatedTest"
    },
    "correlationId": f"ci-cd-test-{int(time.time())}"
}

print(f"Publishing synthetic event to EventBus: {event_bus_name}")
print(f"Event Detail: {json.dumps(event_detail, indent=2)}")

try:
    response = events_client.put_events(
        Entries=[
            {
                'Source': 'com.kiran.media',
                'DetailType': 'VideoReadyNotification V1',
                'Detail': json.dumps(event_detail),
                'EventBusName': event_bus_name
            },
        ]
    )

    if response['FailedEntryCount'] > 0:
        print(f"ERROR: Failed to publish event. Response: {json.dumps(response, indent=2)}")
        exit(1)
    else:
        print(f"SUCCESS: Successfully published synthetic event.")
        print(json.dumps(response, indent=2))
        print(f"::set-output name=expected_video_id::{event_detail['videoId']}") # For GitHub Actions output
        print(f"::set-output name=expected_correlation_id::{event_detail['correlationId']}") # For GitHub Actions output

except Exception as e:
    print(f"ERROR: Exception during put_events: {e}")
    exit(1)