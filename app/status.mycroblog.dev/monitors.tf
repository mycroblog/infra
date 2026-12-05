# 監視するサービス。キーは監視のリソースのアドレスなので、変えると監視が作り直される。
# name は監視の名前 (ドメイン)、public_name はステータスページでの表示名。section と position でページ上の位置を決める (status-page.tf)。
# 障害の通知は Better Stack のチームのメール (既定の escalation policy) に送る。
locals {
  monitors = {
    "0-mycroblog" = {
      name        = "mycroblog.com"
      public_name = "mycroblog.com"
      section     = "instances"
      position    = 0
      # DB への接続まで見る。Neon の compute はジョブの取得で止まらないため、起こすことにはならない
      url = "https://mycroblog.com/health/ready"
    }
    "2-rc" = {
      name        = "rc.mycroblog.dev"
      public_name = "rc.mycroblog.dev"
      section     = "instances"
      position    = 1
      # DB に触れないため Neon を起こさない (app/rc.mycroblog.dev の uptime check と同じ)
      url = "https://rc.mycroblog.dev/health/live"
    }
    "1-docs" = {
      name        = "mycroblog.dev"
      public_name = "mycroblog.dev - Documentation"
      section     = "services"
      position    = 0
      url         = "https://mycroblog.dev/"
    }
    "4-plugins" = {
      name        = "plugins.mycroblog.dev"
      public_name = "plugins.mycroblog.dev - Plugin directory"
      section     = "services"
      position    = 1
      url         = "https://plugins.mycroblog.dev/"
    }
    "3-themes" = {
      name        = "themes.mycroblog.dev"
      public_name = "themes.mycroblog.dev - Theme gallery"
      section     = "services"
      position    = 2
      url         = "https://themes.mycroblog.dev/"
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
