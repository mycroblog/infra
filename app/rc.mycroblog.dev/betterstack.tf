# severity が page のアラート (モジュールが CRITICAL で作るもの) だけを Better Stack に送り、Incident を作る。
# Cloud Monitoring → Webhook の通知チャネル (モジュールの monitoring.page_notification_channels) → Better Stack の Google Monitoring 連携。
# メールと Discord (discord.tf) への通知はこれとは別に続く。
# 死活監視とステータスページは app/status.mycroblog.dev にある。サイトが落ちると、そちらの監視と MyTargetDown の両方で Incident ができうる。

resource "betteruptime_google_monitoring_integration" "page" {
  name = local.host

  # アラートが閉じてから Incident を解決済みにするまでの時間 (app/status.mycroblog.dev の監視と同じ)
  recovery_period = 180

  # 通知は監視と同じくチームのメールだけ
  email = true
  call  = false
  sms   = false
  push  = false
}

resource "google_monitoring_notification_channel" "betterstack" {
  display_name = "Better Stack (page)"
  type         = "webhook_tokenauth"

  # URL を知っていれば誰でも Incident を作れる。provider が sensitive にしておらず、plan は公開の PR にコメントされるため隠す
  labels = {
    url = sensitive(betteruptime_google_monitoring_integration.page.webhook_url)
  }
}
