# 監視するサービス。キーはステータスページの表示順を兼ねる。
# 障害の通知は Better Stack のチームのメール (既定の escalation policy) に送る。
locals {
  monitors = {
    "0-mycroblog" = {
      name = "mycroblog.com"
      # DB への接続まで見る。Neon の compute はジョブの取得で止まらないため、起こすことにはならない
      url = "https://mycroblog.com/health/ready"
    }
    "1-docs" = {
      name = "mycroblog.dev"
      url  = "https://mycroblog.dev/"
    }
    "2-rc" = {
      name = "rc.mycroblog.dev"
      # DB に触れないため Neon を起こさない (app/rc.mycroblog.dev の uptime check と同じ)
      url = "https://rc.mycroblog.dev/health/live"
    }
    "3-themes" = {
      name = "themes.mycroblog.dev"
      url  = "https://themes.mycroblog.dev/"
    }
    "4-plugins" = {
      name = "plugins.mycroblog.dev"
      url  = "https://plugins.mycroblog.dev/"
    }
  }
}

resource "betteruptime_monitor" "this" {
  for_each = local.monitors

  pronounceable_name = each.value.name
  url                = each.value.url
  monitor_type       = "status"
  http_method        = "GET"
  follow_redirects   = true
  verify_ssl         = true

  # Free プランの最短間隔
  check_frequency     = 180
  request_timeout     = 30
  confirmation_period = 60
  recovery_period     = 180

  # 証明書とドメインの期限切れの検知 (ssl_expiration, domain_expiration) は Free プランでは使えない

  email = true
  call  = false
  sms   = false
  push  = false
}
