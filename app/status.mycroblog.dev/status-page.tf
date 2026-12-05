# https://status.mycroblog.dev で公開するステータスページ。
resource "betteruptime_status_page" "this" {
  company_name  = "mycroblog"
  company_url   = "https://mycroblog.dev"
  subdomain     = "mycroblog"
  custom_domain = local.host
  timezone      = "Tokyo"
  # 購読 (subscribable) は Free プランでは変更できない
  published = true
}

# セクションはページの上から順に並ぶ。mycroblog (mycroblog/my) のインスタンスを先に、プロジェクトのサービスを後に出す
resource "betteruptime_status_page_section" "instances" {
  status_page_id = betteruptime_status_page.this.id
  name           = "Instance of mycroblog"
  position       = 0
}

resource "betteruptime_status_page_section" "services" {
  status_page_id = betteruptime_status_page.this.id
  name           = "Services"
  position       = 1
}

resource "betteruptime_status_page_resource" "this" {
  for_each = local.monitors

  status_page_id = betteruptime_status_page.this.id
  status_page_section_id = {
    instances = betteruptime_status_page_section.instances.id
    services  = betteruptime_status_page_section.services.id
  }[each.value.section]
  resource_id   = betteruptime_monitor.this[each.key].id
  resource_type = "Monitor"
  public_name   = each.value.public_name
  position      = each.value.position
  widget_type   = "history"
}

# Better Stack が証明書を発行するため、プロキシしない。
# 向き先は https://betterstack.com/docs/uptime/custom-subdomain/ のもの (status.betteruptime.com は Cloudflare 上にあり、エラー 1014 になる)
resource "cloudflare_dns_record" "status" {
  zone_id = local.zone_id
  type    = "CNAME"
  name    = local.host
  content = "statuspage.betteruptime.com"
  ttl     = 1 # Auto
  proxied = false
}
