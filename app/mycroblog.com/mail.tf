# mycroblog.com のメール。送信は SES (noreply@mycroblog.com) のみで、受信はしない。
# SES のドメインの ID はモジュール (mycroblog-aws の mail) が Easy DKIM で作り、ここではそのレコードと通知の設定を持つ。
# 新しいアカウントの SES はサンドボックスにあり、本番アクセスはコンソールから申請する (mycroblog/my の docs/operations/email-ses.md)。

# Easy DKIM のレコード。SES の DKIM のトークンは常に 3 つ
resource "aws_route53_record" "dkim" {
  count = 3

  zone_id = aws_route53_zone.this.zone_id
  name    = local.dkim_records[count.index].name
  type    = "CNAME"
  records = [local.dkim_records[count.index].rrdata]
  ttl     = 1800
}

locals {
  dkim_records = [for r in module.mycroblog.dns_records : r if strcontains(r.name, "._domainkey.")]
}

# 受信しないことを明示する (Null MX, RFC 7505)
resource "aws_route53_record" "mx" {
  zone_id = aws_route53_zone.this.zone_id
  name    = local.domain
  type    = "MX"
  records = ["0 ."]
  ttl     = 3600
}

# エンベロープの送信者は SES (amazonses.com) のため、このドメインから SPF で送るものはない。
# DMARC は SES の DKIM (d=mycroblog.com) で揃う
resource "aws_route53_record" "spf" {
  zone_id = aws_route53_zone.this.zone_id
  name    = local.domain
  type    = "TXT"
  records = ["v=spf1 -all"]
  ttl     = 3600
}

resource "aws_route53_record" "dmarc" {
  zone_id = aws_route53_zone.this.zone_id
  name    = "_dmarc.${local.domain}"
  type    = "TXT"
  records = ["v=DMARC1; p=quarantine; adkim=s; aspf=r"]
  ttl     = 3600
}

# バウンスと苦情の通知。サーバーの POST /mail/events/ses が受け、その宛先に送らなくなる (mycroblog/my の docs/operations/email.md)。
# サーバーは SignatureVersion 2 の署名しか受け付けない。
# サブスクリプションの確認はサーバーが行う (SubscribeURL に GET する)。raw message delivery は署名が付かないため使わない。
resource "aws_sns_topic" "ses_feedback" {
  name              = "my-ses-feedback"
  signature_version = 2
}

data "aws_iam_policy_document" "ses_feedback" {
  statement {
    actions   = ["SNS:Publish"]
    resources = [aws_sns_topic.ses_feedback.arn]

    principals {
      type        = "Service"
      identifiers = ["ses.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }
  }
}

resource "aws_sns_topic_policy" "ses_feedback" {
  arn    = aws_sns_topic.ses_feedback.arn
  policy = data.aws_iam_policy_document.ses_feedback.json
}

resource "aws_ses_identity_notification_topic" "ses_feedback" {
  for_each = toset(["Bounce", "Complaint"])

  identity                 = local.domain
  notification_type        = each.key
  topic_arn                = aws_sns_topic.ses_feedback.arn
  include_original_headers = false

  # ドメインの ID はモジュールが作る
  depends_on = [module.mycroblog, aws_sns_topic_policy.ses_feedback]
}

# バウンスと苦情があった宛先には、アカウント全体で送らない
resource "aws_sesv2_account_suppression_attributes" "this" {
  suppressed_reasons = ["BOUNCE", "COMPLAINT"]
}

resource "aws_sns_topic_subscription" "ses_feedback" {
  topic_arn = aws_sns_topic.ses_feedback.arn
  protocol  = "https"
  endpoint  = "https://${local.domain}/mail/events/ses"

  # サーバーが確認するまで待つ
  endpoint_auto_confirms          = true
  confirmation_timeout_in_minutes = 5
}

# サーバーは SES v2 の SendEmail を Raw (MIME) で呼ぶため ses:SendRawEmail が要るが、mycroblog-aws は ses:SendEmail しか許可しない。
# mycroblog/my で直り ref を上げたら削除する
resource "aws_iam_role_policy" "ses_send_raw" {
  name = "ses-send-raw"
  role = "my-task" # mycroblog-aws のタスクのロール (<name>-task)

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "ses:SendRawEmail"
      Resource = "arn:aws:ses:${local.region}:${local.account_id}:identity/${local.domain}"
    }]
  })
}
