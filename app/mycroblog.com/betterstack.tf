# severity が page のアラームだけ、Better Stack に Incident を作る。アラームが OK に戻ったら解決済みにする。
# CloudWatch のアラーム → SNS (モジュールの monitoring.page_notification_topic_arns) → Lambda → Better Stack の API。
# Better Stack の AWS CloudWatch 連携は有料プランの機能のため、Incident の API を呼ぶ (app/rc.mycroblog.dev/betterstack.tf と同じ)。
# Discord (discord.tf) とは経路を分け、Better Stack への再試行で Discord に二重に投稿しないようにしている。
# 死活監視とステータスページは app/status.mycroblog.dev にある。サイトが落ちると、そちらの監視と MyTargetDown の両方で Incident ができうる。

# Better Stack の API トークン。値は state に残さないよう OpenTofu では管理せず、手動で登録する:
#   aws secretsmanager put-secret-value --region ap-southeast-1 --secret-id my-betterstack-api-token --secret-string '<value>'
# 登録するまでは、page のアラームのたびに Lambda が失敗する (メールと Discord には届く)
resource "aws_secretsmanager_secret" "betterstack_api_token" {
  name = "my-betterstack-api-token"
}

resource "aws_sns_topic" "betterstack_incidents" {
  name = "my-betterstack-incidents"
}

data "archive_file" "betterstack_incidents" {
  type        = "zip"
  source_file = "${path.module}/betterstack-incidents/main.py"
  output_path = "${path.module}/.terraform/tmp/betterstack-incidents.zip"
}

data "aws_iam_policy_document" "betterstack_incidents_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "betterstack_incidents" {
  name               = "my-betterstack-incidents"
  assume_role_policy = data.aws_iam_policy_document.betterstack_incidents_trust.json
}

resource "aws_cloudwatch_log_group" "betterstack_incidents" {
  name              = "/aws/lambda/my-betterstack-incidents"
  retention_in_days = 30
}

# 自分のロググループへの書き込みと、API トークンの読み取りだけを許す
data "aws_iam_policy_document" "betterstack_incidents" {
  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.betterstack_incidents.arn}:*"]
  }

  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_secretsmanager_secret.betterstack_api_token.arn]
  }
}

resource "aws_iam_role_policy" "betterstack_incidents" {
  role   = aws_iam_role.betterstack_incidents.id
  policy = data.aws_iam_policy_document.betterstack_incidents.json
}

resource "aws_lambda_function" "betterstack_incidents" {
  function_name    = "my-betterstack-incidents"
  role             = aws_iam_role.betterstack_incidents.arn
  runtime          = "python3.13"
  handler          = "main.handler"
  filename         = data.archive_file.betterstack_incidents.output_path
  source_code_hash = data.archive_file.betterstack_incidents.output_base64sha256
  timeout          = 60

  environment {
    variables = {
      HOST            = local.domain
      SECRET_ID       = aws_secretsmanager_secret.betterstack_api_token.arn
      REQUESTER_EMAIL = "ops@mycroblog.dev"
    }
  }

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.betterstack_incidents.name
  }

  depends_on = [aws_iam_role_policy.betterstack_incidents]
}

resource "aws_lambda_permission" "betterstack_incidents" {
  statement_id  = "sns"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.betterstack_incidents.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.betterstack_incidents.arn
}

resource "aws_sns_topic_subscription" "betterstack_incidents" {
  topic_arn = aws_sns_topic.betterstack_incidents.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.betterstack_incidents.arn

  depends_on = [aws_lambda_permission.betterstack_incidents]
}
