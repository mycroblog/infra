# mycroblog の本体。公開モジュール mycroblog-aws を使い、ECS on Fargate を CloudFront と ALB の後ろで動かす。
# ref と image.version は同じリリースに揃えること。image を変えた apply がアップグレードになり、
# migrate.sh がマイグレーションのタスクで my upgrade を実行して、成功してからサービスが新しいイメージに移る。
#
# 初回は、secret だけを先に作って値を入れてから全体を apply する (mycroblog/my の docs/operations/deploy-opentofu.md)。
# secret の値 (aws_secretsmanager_secret_version) は secret を名前で参照するため、secret を作った後の apply で入れる:
#   tofu apply -target=module.mycroblog.module.secrets -target=module.mycroblog.module.kek_secrets_manager
#   tofu apply -target=aws_secretsmanager_secret_version.database_url -target=aws_secretsmanager_secret_version.database_url_pooled
#   tofu output kek  # の command で KEK を、my-vapid-key を同様に取り出し、このアカウントの外に保管する
# apply を実行する環境には aws と jq、このアカウントの認証情報が必要 (migrate.sh)。

locals {
  # サーバーのイメージ。変えると apply がアップグレードになる
  version      = "0.5.5"
  image_digest = "sha256:2f9cc83d7df97b1d86e594e8c64edd7d9d8756e93699655f4cc033325857f8ac"

  neon_org_id = "org-summer-tree-22909412" # rc と同じ組織
}

module "mycroblog" {
  source = "git::https://github.com/mycroblog/my.git//deploy/opentofu/mycroblog-aws?ref=v0.5.5&depth=1"

  host = local.domain
  image = {
    version = local.version
    digest  = local.image_digest
  }
  # Fargate では arm64 の方が安い。イメージは両方ある
  architecture    = "arm64"
  console_enabled = var.console_enabled

  # タスクにパブリック IP を付けて外に出る。NAT ゲートウェイより安い (受け付けるのは ALB からのみ)
  network = {
    egress             = "public-ip"
    availability_zones = ["ap-southeast-1a", "ap-southeast-1b"]
  }

  # CloudFront を ALB の前に置き、/media/ をエッジでキャッシュする。ALB は CloudFront からのみ受け付ける。
  # CloudFront からの転送は月 1 TB まで無料で、ALB (オリジン) から CloudFront への転送は課金されない。
  # 新しいアカウントで CloudFront の利用確認が要ると言われたら、サポートに問い合わせる間は kind を外して ALB に直接向ける
  ingress = {
    kind                       = "cloudfront"
    certificate_arn            = aws_acm_certificate_validation.this.certificate_arn
    cloudfront_certificate_arn = aws_acm_certificate_validation.cloudfront.certificate_arn
    route53_zone_id            = aws_route53_zone.this.zone_id
  }

  # Neon は下の module "db" で作り、URL をモジュールが作る secret に書き込む
  database = {
    kind   = "external"
    pooled = true
  }

  media = { bucket_name = "mycroblog-com-media" }

  # SES。ドメインの ID はモジュールが作り、DKIM などのレコードは mail.tf で作る
  mail = { from = "noreply@${local.domain}" }

  monitoring = {
    notification_emails = ["ops@mycroblog.dev"]
    # Discord の #mycroblog-com (discord.tf)
    notification_topic_arns = [aws_sns_topic.discord_alerts.arn]
    # page のアラームだけ Better Stack の Incident にもする (betterstack.tf)
    page_notification_topic_arns = [aws_sns_topic.betterstack_incidents.arn]
    # MyRemoteMediaCacheOverLimit のしきい値。リモートメディアのキャッシュの上限 4 GiB の 1.2 倍。
    # 上限そのものは DB のインスタンス設定 remote_media_cache_max_bytes で、ここからは変えられない
    # (管理画面の /admin/settings/federation で 4096 MiB にする)。変えるときは両方を揃えること
    remote_media_cache_limit_bytes = floor(1.2 * 4 * 1024 * 1024 * 1024)
  }

  # AWS と Cloudflare の費用を 1 日 1 回取り込み、管理画面の費用に出す (billing.tf)。
  # billing section は billing_sources = aws に固定するため使わず、settings で両方を指定し、AWS の権限は billing.tf で付ける
  secrets = [
    "billing_cloudflare_api_token",
    # Turnstile のシークレットキー (captcha.tf)
    "captcha_secret_key",
  ]

  settings = {
    billing_sources               = "aws,cloudflare"
    billing_cloudflare_account_id = local.cloudflare_account_id
    # app/status.mycroblog.dev の Better Stack のステータスページ
    status_page_url = "https://status.mycroblog.dev"
    # SES のバウンスと苦情の通知を受ける SNS のトピック (mail.tf)
    mail_ses_sns_topic_arn = aws_sns_topic.ses_feedback.arn
    # サインイン、サインアップ、パスワードリセットの申請のフォームを Cloudflare Turnstile で守る (captcha.tf)
    captcha          = "turnstile"
    captcha_site_key = cloudflare_turnstile_widget.this.sitekey
  }
}

variable "console_enabled" {
  description = "console のタスク定義を作る。使う間だけ -var console_enabled=true で apply する"
  type        = bool
  default     = false
}

# ALB の証明書 (ap-southeast-1)。モジュールは検証済みの ARN を受け取る
resource "aws_acm_certificate" "this" {
  domain_name       = local.domain
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "certificate_validation" {
  for_each = {
    for o in aws_acm_certificate.this.domain_validation_options : o.domain_name => o
  }

  zone_id = aws_route53_zone.this.zone_id
  name    = each.value.resource_record_name
  type    = each.value.resource_record_type
  records = [each.value.resource_record_value]
  ttl     = 300
}

resource "aws_acm_certificate_validation" "this" {
  certificate_arn         = aws_acm_certificate.this.arn
  validation_record_fqdns = [for r in aws_route53_record.certificate_validation : r.fqdn]
}

# CloudFront の証明書。CloudFront は us-east-1 の証明書しか使えない。
# ACM の DNS 検証のレコードはアカウントとドメインごとに同じため、上の検証レコードをそのまま使う
resource "aws_acm_certificate" "cloudfront" {
  provider = aws.us_east_1

  domain_name       = local.domain
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_acm_certificate_validation" "cloudfront" {
  provider = aws.us_east_1

  certificate_arn         = aws_acm_certificate.cloudfront.arn
  validation_record_fqdns = [for r in aws_route53_record.certificate_validation : r.fqdn]

  lifecycle {
    precondition {
      condition = alltrue([
        for o in aws_acm_certificate.cloudfront.domain_validation_options :
        contains([for r in aws_route53_record.certificate_validation : trimsuffix(r.fqdn, ".")], trimsuffix(o.resource_record_name, "."))
      ])
      error_message = "us-east-1 の証明書の検証レコードが ap-southeast-1 のものと異なります。検証レコードを別に作ること。"
    }
  }
}

# ---------------------------------------------------------------------------------------------------------------------------------
# Neon: ジョブを DB から毎秒取りに行くため compute が止まらず、Free プランの枠は月の途中で尽きる。組織を Launch プランにすること。
# パスワードが state に入る。provider は unmaintained (db-neon の README 参照)。
# internal のモジュールは入出力の互換性が保証されないため、ref を上げるときは差分を確認すること。

module "db" {
  source = "git::https://github.com/mycroblog/my.git//deploy/opentofu/modules/internal/db-neon?ref=v0.5.5&depth=1"

  org_id    = local.neon_org_id
  name      = "mycroblog-com"
  region_id = "aws-ap-southeast-1"
  # mycroblog-aws の secret の名前 (<name>-database-url)。ここでは backend として使わないため、出力の URL だけを読む
  url_secret_id        = "my-database-url"
  pooled_url_secret_id = "my-database-url-pooled"
}

# write-only のため、URL を変えたら secret_string_wo_version を上げる。新しい値は次に起動したタスクから使われる
resource "aws_secretsmanager_secret_version" "database_url" {
  secret_id                = "my-database-url"
  secret_string_wo         = module.db.connection_uri
  secret_string_wo_version = 1
}

# サービスが使う URL。接続プールの上限 (pool_max_conns) を rc と同じにする
resource "aws_secretsmanager_secret_version" "database_url_pooled" {
  secret_id                = "my-database-url-pooled"
  secret_string_wo         = "${module.db.connection_uri_pooler}${strcontains(module.db.connection_uri_pooler, "?") ? "&" : "?"}pool_max_conns=16"
  secret_string_wo_version = 1
}

output "kek" {
  description = "KEK の場所と、取り出すコマンド。初回に一度取り出して、このアカウントの外に保管する"
  value       = module.mycroblog.kek
}

output "secrets_to_fill" {
  value = module.mycroblog.secrets_to_fill
}

output "console" {
  description = "console.sh に渡す: tofu output -json console | .terraform/modules/mycroblog/deploy/opentofu/console.sh <my のコマンド>"
  value       = module.mycroblog.console
}
