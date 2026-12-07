# アラームを Discord の #mycroblog-com (service/discord/channels.tf) にも流す。
# CloudWatch のアラーム → SNS (モジュールの monitoring.notification_topic_arns) → Lambda → Discord の Webhook。
# SNS から Discord へ直接は送れない (HTTPS のサブスクリプションの確認に応えられず、ペイロードの形式も違う) ため Lambda で中継する。

locals {
  # #mycroblog-com。discord_channel は ID でしか引けないため直接書く
  discord_alert_channel_id = "1579485170262614097"
}

# Webhook URL はトークンを含むため、url ではなく sensitive な token から組み立てる (service/discord/github.tf と同じ)
resource "discord_webhook" "alerts" {
  channel_id = local.discord_alert_channel_id
  name       = "mycroblog.com"
}

resource "aws_sns_topic" "discord_alerts" {
  name = "my-discord-alerts"
}

data "archive_file" "discord_alerts" {
  type        = "zip"
  source_file = "${path.module}/discord-alerts/main.py"
  output_path = "${path.module}/.terraform/tmp/discord-alerts.zip"
}

data "aws_iam_policy_document" "discord_alerts_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "discord_alerts" {
  name               = "my-discord-alerts"
  assume_role_policy = data.aws_iam_policy_document.discord_alerts_trust.json
}

resource "aws_cloudwatch_log_group" "discord_alerts" {
  name              = "/aws/lambda/my-discord-alerts"
  retention_in_days = 30
}

# 自分のロググループへの書き込みだけを許す
data "aws_iam_policy_document" "discord_alerts" {
  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.discord_alerts.arn}:*"]
  }
}

resource "aws_iam_role_policy" "discord_alerts" {
  role   = aws_iam_role.discord_alerts.id
  policy = data.aws_iam_policy_document.discord_alerts.json
}

resource "aws_lambda_function" "discord_alerts" {
  function_name    = "my-discord-alerts"
  role             = aws_iam_role.discord_alerts.arn
  runtime          = "python3.13"
  handler          = "main.handler"
  filename         = data.archive_file.discord_alerts.output_path
  source_code_hash = data.archive_file.discord_alerts.output_base64sha256
  timeout          = 30

  environment {
    variables = {
      DISCORD_WEBHOOK_URL = "https://discord.com/api/webhooks/${discord_webhook.alerts.id}/${discord_webhook.alerts.token}"
    }
  }

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.discord_alerts.name
  }

  depends_on = [aws_iam_role_policy.discord_alerts]
}

resource "aws_lambda_permission" "discord_alerts" {
  statement_id  = "sns"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.discord_alerts.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.discord_alerts.arn
}

resource "aws_sns_topic_subscription" "discord_alerts" {
  topic_arn = aws_sns_topic.discord_alerts.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.discord_alerts.arn

  depends_on = [aws_lambda_permission.discord_alerts]
}
