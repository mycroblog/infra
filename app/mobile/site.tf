# mycroblog/mobile の Site ワークフロー (.github/workflows/site.yml) が、mobile.mycroblog.dev (Worker mobile-site) と
# テスターの管理ページ (Worker mobile-testers) をデプロイするための設定。
# 管理ページの鍵は、このワークフローが Secret Manager から読む (service/gcp/mobile-secrets.tf)

# main からのジョブだけが使えるようにし、PR のブランチからトークンと鍵を使えなくする
resource "github_repository_environment" "site" {
  repository  = local.github_repository
  environment = "site"

  deployment_branch_policy {
    protected_branches     = false
    custom_branch_policies = true
  }
}

resource "github_repository_environment_deployment_policy" "site_main" {
  repository     = local.github_repository
  environment    = github_repository_environment.site.environment
  branch_pattern = "main"
}

# 権限は中継サーバーのもの (relay.tf) と同じで、Custom Domain の登録にも足りる。片方だけを無効にできるよう、トークンは分ける。
# 値は state に入る (state は Cloud KMS で暗号化している)。作り直すには -replace で apply する
resource "cloudflare_account_token" "site" {
  account_id = local.cloudflare_account_id
  name       = "mycroblog/mobile site deploy"

  policies = local.worker_deploy_policies
}

resource "github_actions_environment_secret" "site_cloudflare_api_token" {
  repository  = local.github_repository
  environment = github_repository_environment.site.environment
  secret_name = "CLOUDFLARE_API_TOKEN"
  value       = cloudflare_account_token.site.value
}

resource "github_actions_environment_variable" "site" {
  for_each = {
    CLOUDFLARE_ACCOUNT_ID               = local.cloudflare_account_id
    FIREBASE_WORKLOAD_IDENTITY_PROVIDER = google_iam_workload_identity_pool_provider.github_actions.name
  }

  repository    = local.github_repository
  environment   = github_repository_environment.site.environment
  variable_name = each.key
  value         = each.value
}
