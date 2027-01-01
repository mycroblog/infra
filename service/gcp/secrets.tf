# GitHub Actions で利用する外部サービスの認証情報。
# 値は state に残さないよう OpenTofu では管理せず、以下で手動登録する。
#   gcloud secrets versions add <secret_id> --data-file=-
# plan 用には読み取り専用の認証情報を登録すること。

locals {
  ci_secrets = {
    "cloudflare-api-token-plan"    = google_service_account.tofu_plan.member
    "cloudflare-api-token-apply"   = google_service_account.tofu_apply.member
    "github-app-private-key-plan"  = google_service_account.tofu_plan.member
    "github-app-private-key-apply" = google_service_account.tofu_apply.member
    # Neon の API キーには読み取り専用の権限がないため、plan 用と apply 用で権限は同じになる。
    # 漏洩したときに失効させるキーの範囲を分けるため、キーは別々に発行する。
    "neon-api-key-plan"  = google_service_account.tofu_plan.member
    "neon-api-key-apply" = google_service_account.tofu_apply.member
    # Better Stack (Uptime) の API トークンも読み取り専用の権限がないため、同じ理由で別々に発行する。
    "betterstack-api-token-plan"  = google_service_account.tofu_plan.member
    "betterstack-api-token-apply" = google_service_account.tofu_apply.member
  }
}

resource "google_project_service" "secretmanager" {
  service            = "secretmanager.googleapis.com"
  disable_on_destroy = false
}

resource "google_secret_manager_secret" "ci" {
  for_each = local.ci_secrets

  secret_id = each.key

  replication {
    auto {}
  }

  depends_on = [google_project_service.secretmanager]
}

resource "google_secret_manager_secret_iam_member" "ci" {
  for_each = local.ci_secrets

  secret_id = google_secret_manager_secret.ci[each.key].id
  role      = "roles/secretmanager.secretAccessor"
  member    = each.value
}

# メンバーの転送先メールアドレス。公開リポジトリに個人のアドレスを置かないため Secret Manager で管理する。
# 値は {"<GitHub login>": "<email>"} の JSON で、members.yaml の全メンバー分を登録すること。
resource "google_secret_manager_secret" "member_emails" {
  secret_id = "member-emails"

  replication {
    auto {}
  }

  depends_on = [google_project_service.secretmanager]
}

resource "google_secret_manager_secret_iam_member" "member_emails" {
  for_each = {
    plan  = google_service_account.tofu_plan.member
    apply = google_service_account.tofu_apply.member
  }

  secret_id = google_secret_manager_secret.member_emails.id
  role      = "roles/secretmanager.secretAccessor"
  member    = each.value
}

# service/discord と、アラート用の Webhook を作る app/mycroblog.com、app/rc.mycroblog.dev で使う Discord の Bot トークン。
# Discord の Bot トークンには読み取り専用の権限がないため、plan と apply で同じ Bot のトークンを共有する。
resource "google_secret_manager_secret" "discord_bot_token" {
  secret_id = "discord-bot-token"

  replication {
    auto {}
  }

  depends_on = [google_project_service.secretmanager]
}

resource "google_secret_manager_secret_iam_member" "discord_bot_token" {
  for_each = {
    plan  = google_service_account.tofu_plan.member
    apply = google_service_account.tofu_apply.member
  }

  secret_id = google_secret_manager_secret.discord_bot_token.id
  role      = "roles/secretmanager.secretAccessor"
  member    = each.value
}
