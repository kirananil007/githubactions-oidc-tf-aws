terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  backend "s3" {
    bucket         = "eventbus-terraform-state-kiran"
    key            = "infra/dev.tfstate"
    region         = "us-east-1"
    dynamodb_table = "eventbus-terraform-locks-kiran"
    encrypt        = true
  }
}

provider "aws" {
  region = "us-east-1"
}


# EventBridge bus named "eventbus" in us-east-2
resource "aws_cloudwatch_event_bus" "eventbus" {
  name = "event-sqs-bus"
   
  tags = {
    Name        = "eventbus"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }
}

# SQS queue for the message-driven app to consume events
resource "aws_sqs_queue" "video_ready_notification_queue" {
  name                       = "video-ready-notification-app-queue"
  delay_seconds              = 0
  max_message_size           = 262144 # 256 KB
  message_retention_seconds  = 345600 # 4 days (to handle app downtime)
  receive_wait_time_seconds  = 0
  visibility_timeout_seconds = 30 # Time for app to process before message becomes visible again
  tags = {
    Name        = "VideoReadyNotificationQueue"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }
}

# EventBridge rule to capture "VideoReadyNotification V1" events
resource "aws_cloudwatch_event_rule" "video_ready_notification_rule" {
  name           = "video-ready-notification-v1-rule"
  description    = "Routes VideoReadyNotification V1 events to SQS queue"
  event_bus_name = aws_cloudwatch_event_bus.eventbus.name

  event_pattern = jsonencode({
    "detail-type" : ["VideoReadyNotification V1"],
    "source" : ["com.kiran.media"]
  })

  tags = {
    Name        = "VideoReadyNotificationRule"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }
}

# EventBridge target: SQS queue for the rule
resource "aws_cloudwatch_event_target" "video_ready_notification_target_sqs" {
  rule           = aws_cloudwatch_event_rule.video_ready_notification_rule.name
  arn            = aws_sqs_queue.video_ready_notification_queue.arn
  event_bus_name = aws_cloudwatch_event_bus.eventbus.name # Important for custom bus targets
}

# SQS Queue Policy: Allow EventBridge to send messages to the queue
resource "aws_sqs_queue_policy" "sqs_allow_eventbridge_policy" {
  queue_url = aws_sqs_queue.video_ready_notification_queue.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Principal = {
          Service = "events.amazonaws.com"
        },
        Action   = "sqs:SendMessage",
        Resource = aws_sqs_queue.video_ready_notification_queue.arn,
        Condition = {
          ArnEquals = {
            "aws:SourceArn" = aws_cloudwatch_event_rule.video_ready_notification_rule.arn
          }
        }
      }
    ]
  })
}

