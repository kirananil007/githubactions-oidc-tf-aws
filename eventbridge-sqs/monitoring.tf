# SNS topic for notifications
resource "aws_sns_topic" "event_bus_alarms" {
  name = "event-bus-alarms"
  tags = {
    Name        = "EventBusAlarmsTopic"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }
}


# Alarm: Failed Invocations for the VideoReadyNotification rule
resource "aws_cloudwatch_metric_alarm" "eventbridge_failed_invocations_alarm" {
  alarm_name          = "EventBus-VideoReadyNotification-FailedInvocations"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "FailedInvocations"
  namespace           = "AWS/Events"
  period              = 300 # 5 minutes
  statistic           = "Sum"
  threshold           = 0   # Any failed invocation (value > 0) will trigger the alarm
  treat_missing_data  = "notBreaching" # Don't alarm if no data

  dimensions = {
    RuleName     = aws_cloudwatch_event_rule.video_ready_notification_rule.name
    EventBusName = aws_cloudwatch_event_bus.eventbus.name
  }

  alarm_description = "Alarm if EventBridge fails to invoke the SQS target for VideoReadyNotification events."
  alarm_actions     = [aws_sns_topic.event_bus_alarms.arn]
  ok_actions        = [aws_sns_topic.event_bus_alarms.arn]

  tags = {
    Name        = "EventBridgeFailedInvocationsAlarm"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }
}

resource "aws_cloudwatch_metric_alarm" "sqs_queue_depth_alarm" {
  alarm_name          = "SQS-VideoReadyNotification-HighQueueDepth"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "ApproximateNumberOfMessagesVisible"
  namespace           = "AWS/SQS"
  period              = 300 # 5 minutes (3 periods = 15 minutes)
  statistic           = "Average"
  threshold           = 100 # Example: alarm if more than 100 messages are visible
  treat_missing_data  = "notBreaching"

  dimensions = {
    QueueName = aws_sqs_queue.video_ready_notification_queue.name
  }

  alarm_description = "Alarm if the SQS queue for VideoReadyNotification has a high number of visible messages."
  alarm_actions     = [aws_sns_topic.event_bus_alarms.arn]
  ok_actions        = [aws_sns_topic.event_bus_alarms.arn]

  tags = {
    Name        = "SQSQueueDepthAlarm"
    Environment = "development"
    Project     = "github"
    Owner       = "Kiran Anil"
  }
}