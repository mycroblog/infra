# 通知の中継サーバー (mycroblog/mobile の relay/。Cloudflare Workers の mobile-relay) が FCM に送信するための SA。
# 鍵は state に残さないよう OpenTofu では管理しない。発行の手順は README.md を参照。
resource "google_service_account" "relay" {
  account_id   = "push-relay"
  display_name = "Push relay (Cloudflare Workers)"
}

# メッセージの送信 (cloudmessaging.messages.create) を含む、FCM だけのロール
resource "google_project_iam_member" "relay_fcm" {
  project = local.project_id
  role    = "roles/firebasecloudmessaging.admin"
  member  = google_service_account.relay.member
}

output "relay_service_account" {
  value = google_service_account.relay.email
}
