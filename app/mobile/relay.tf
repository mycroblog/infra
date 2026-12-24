# 通知の中継サーバー (mycroblog/mobile の relay/。Cloudflare Workers の mobile-relay) が FCM に送信するための SA。
# 鍵は state に残さないよう OpenTofu では管理せず、Secret Manager に手動で登録する。手順は README.md を参照。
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

# mycroblog/mobile の Relay ワークフロー (.github/workflows/relay.yml) が中継サーバーをデプロイするための設定。
# Environment relay は mycroblog/mobile で手動で作ったもので、main ブランチに限定してある。ここでは変数と Secret だけを追加する。
# APNs と FCM の鍵は、このワークフローが Secret Manager から読む (service/gcp/mobile-secrets.tf)

locals {
  cloudflare_account_id = "994aaaf195ab62477609d5dd730e0b8f"
  cloudflare_zone_id    = "d1efd91243643b316be9e4fa39dbd265" # mycroblog.dev

  relay_environment = "relay"

  # デプロイ用の API トークンの権限
  #   - Workers Scripts Write: wrangler deploy と Worker の秘密の登録
  #   - D1 Write: データベースの作成とマイグレーション
  #   - Workers Routes Write, Zone Read: mobile.mycroblog.dev/push/* のルート
  relay_account_permissions = toset(["Workers Scripts Write", "D1 Write"])
  relay_zone_permissions    = toset(["Workers Routes Write", "Zone Read"])
}

locals {
  worker_deploy_policies = [
    {
      effect            = "allow"
      permission_groups = [for p in local.relay_account_permissions : { id = one(data.cloudflare_account_api_token_permission_groups_list.relay[p].result).id }]
      resources         = jsonencode({ "com.cloudflare.api.account.${local.cloudflare_account_id}" = "*" })
    },
    {
      effect            = "allow"
      permission_groups = [for p in local.relay_zone_permissions : { id = one(data.cloudflare_account_api_token_permission_groups_list.relay[p].result).id }]
      resources         = jsonencode({ "com.cloudflare.api.account.zone.${local.cloudflare_zone_id}" = "*" })
    },
  ]
}

data "cloudflare_account_api_token_permission_groups_list" "relay" {
  for_each = setunion(local.relay_account_permissions, local.relay_zone_permissions)

  account_id = local.cloudflare_account_id
  name       = each.key
}

# 値は state に入る (state は Cloud KMS で暗号化している)。作り直すには -replace で apply する。
# アカウントの権限は、アカウント内のすべての Worker と D1 のデータベースが対象になる
resource "cloudflare_account_token" "relay" {
  account_id = local.cloudflare_account_id
  name       = "mycroblog/mobile relay deploy"

  policies = local.worker_deploy_policies
}

resource "github_actions_environment_secret" "relay_cloudflare_api_token" {
  repository  = local.github_repository
  environment = local.relay_environment
  secret_name = "CLOUDFLARE_API_TOKEN"
  value       = cloudflare_account_token.relay.value
}

resource "github_actions_environment_variable" "relay" {
  for_each = {
    CLOUDFLARE_ACCOUNT_ID               = local.cloudflare_account_id
    FIREBASE_WORKLOAD_IDENTITY_PROVIDER = google_iam_workload_identity_pool_provider.github_actions.name
  }

  repository    = local.github_repository
  environment   = local.relay_environment
  variable_name = each.key
  value         = each.value
}
