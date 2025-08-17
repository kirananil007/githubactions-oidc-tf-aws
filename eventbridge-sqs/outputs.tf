output "event_bus_name" {
  value       = aws_cloudwatch_event_bus.eventbus.name
  description = "Name of the created EventBridge bus"
}

output "sqs_queue_url" {
  value       = aws_sqs_queue.video_ready_notification_queue.id
  description = "URL of the SQS queue consuming VideoReadyNotification events"
}

output "sqs_queue_arn" {
  value       = aws_sqs_queue.video_ready_notification_queue.arn
  description = "ARN of the SQS queue consuming VideoReadyNotification events"
}
output "sns_alarm_topic_arn" {
  value       = aws_sns_topic.event_bus_alarms.arn
  description = "ARN of the SNS topic for EventBridge alarms. Subscribe your email here."
}