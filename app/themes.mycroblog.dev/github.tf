# mycroblog/theme の deploy/deploy.sh が使う API トークン。
#   - Workers Scripts Write: wrangler deploy (Worker 本体、静的アセット、R2 のバインディング)
#   - Workers R2 Storage Write: wrangler r2 object put (スクリーンショットのアップロード)
# どちらもアカウント単位で、R2 はアカウント内のすべてのバケットが対象になる。ゾーンの権限は持たない (ルートを宣言しないため)。
# 値は state に入る (state は Cloud KMS で暗号化している)。作り直すには -replace で apply する。
data "cloudflare_account_api_token_permission_groups_list" "deploy" {
  for_each = toset(["Workers Scripts Write", "Workers R2 Storage Write"])

  account_id = local.account_id
  name       = each.key
}

resource "cloudflare_account_token" "deploy" {
  account_id = local.account_id
  name       = "mycroblog/theme deploy"

  policies = [{
    effect            = "allow"
    permission_groups = [for g in data.cloudflare_account_api_token_permission_groups_list.deploy : { id = one(g.result).id }]
    resources         = jsonencode({ "com.cloudflare.api.account.${local.account_id}" = "*" })
  }]
}

# Deploy の workflow (environment: production) の最初の実行で GitHub が作った Environment
import {
  to = github_repository_environment.production
  id = "${local.repository}:${local.environment}"
}

# main からのジョブだけが使えるようにし、PR のブランチからトークンを使えなくする
resource "github_repository_environment" "production" {
  repository  = local.repository
  environment = local.environment

  deployment_branch_policy {
    protected_branches     = false
    custom_branch_policies = true
  }
}

resource "github_repository_environment_deployment_policy" "main" {
  repository     = local.repository
  environment    = github_repository_environment.production.environment
  branch_pattern = "main"
}

resource "github_actions_environment_variable" "account_id" {
  repository    = local.repository
  environment   = github_repository_environment.production.environment
  variable_name = "CLOUDFLARE_ACCOUNT_ID"
  value         = local.account_id
}

resource "github_actions_environment_secret" "api_token" {
  repository  = local.repository
  environment = github_repository_environment.production.environment
  secret_name = "CLOUDFLARE_API_TOKEN"
  value       = cloudflare_account_token.deploy.value
}
