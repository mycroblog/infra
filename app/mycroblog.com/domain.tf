# mycroblog.com のドメインとホストゾーン。
# ドメインはコンソールから登録した。登録者などの連絡先は公開リポジトリに置かないため管理しない。
resource "aws_route53domains_registered_domain" "this" {
  provider = aws.us_east_1

  domain_name   = local.domain
  auto_renew    = true
  transfer_lock = true

  admin_privacy      = true
  billing_privacy    = true
  registrant_privacy = true
  tech_privacy       = true

  name_server {
    name = "ns-1364.awsdns-42.org"
  }
  name_server {
    name = "ns-1773.awsdns-29.co.uk"
  }
  name_server {
    name = "ns-422.awsdns-52.com"
  }
  name_server {
    name = "ns-542.awsdns-03.net"
  }

  lifecycle {
    prevent_destroy = true

    precondition {
      condition     = toset([for ns in aws_route53_zone.this.name_servers : trimsuffix(ns, ".")]) == toset(["ns-1364.awsdns-42.org", "ns-1773.awsdns-29.co.uk", "ns-422.awsdns-52.com", "ns-542.awsdns-03.net"])
      error_message = "ドメインのネームサーバーがホストゾーンのものと一致しません。"
    }
  }
}

# ドメインの登録時に Route 53 が作成したものを import した
resource "aws_route53_zone" "this" {
  name    = local.domain
  comment = "mycroblog.com"

  lifecycle {
    prevent_destroy = true
  }
}
