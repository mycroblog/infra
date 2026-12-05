# mycroblog/plugin の CI が R2 にアップロードするための API トークン。権限は 2 つのバケットのオブジェクトの読み書きだけ。
# R2 の S3 互換 API では、トークンの ID が Access Key ID、トークンの値の SHA-256 が Secret Access Key になる。
# 値は state に入る (state は Cloud KMS で暗号化している)。作り直すには -replace で apply する。
data "cloudflare_account_api_token_permission_groups_list" "r2_item_write" {
  account_id = local.account_id
  name       = "Workers R2 Storage Bucket Item Write"
}

resource "cloudflare_account_token" "apt" {
  account_id = local.account_id
  name       = "mycroblog/plugin apt (R2)"

  policies = [{
    effect            = "allow"
    permission_groups = [{ id = one(data.cloudflare_account_api_token_permission_groups_list.r2_item_write.result).id }]
    resources = jsonencode({
      for b in [cloudflare_r2_bucket.public, cloudflare_r2_bucket.state] :
      "com.cloudflare.edge.r2.bucket.${local.account_id}_default_${b.name}" => "*"
    })
  }]
}

# 公開の workflow が使う Environment。タグ plugins/*/v* からのジョブだけが使えるようにし、main 以外からの公開を防ぐ。
resource "github_repository_environment" "apt" {
  repository  = local.repository
  environment = local.environment

  deployment_branch_policy {
    protected_branches     = false
    custom_branch_policies = true
  }
}

resource "github_repository_environment_deployment_policy" "apt_tags" {
  repository  = local.repository
  environment = github_repository_environment.apt.environment
  tag_pattern = "plugins/*/v*"
}

resource "github_actions_environment_variable" "apt" {
  for_each = {
    R2_ACCOUNT_ID    = local.account_id
    R2_PUBLIC_BUCKET = cloudflare_r2_bucket.public.name
    R2_STATE_BUCKET  = cloudflare_r2_bucket.state.name

    # 全世代の公開鍵の ASCII armor を世代順に連結したもの。apt/mycroblog.asc はここから作る。
    # ローテーションの間は古い鍵と新しい鍵の両方が入り、署名を切り替える前に利用者へ新しい鍵を届けられる
    APT_PUBLIC_KEYS = join("\n", [for k in sort(local.apt_signing_keys) : trimspace(gpg_key_pair.apt_signing[k].public_key)])
  }

  repository    = local.repository
  environment   = github_repository_environment.apt.environment
  variable_name = each.key
  value         = each.value
}

resource "github_actions_environment_secret" "apt" {
  for_each = {
    R2_ACCESS_KEY_ID     = cloudflare_account_token.apt.id
    R2_SECRET_ACCESS_KEY = sha256(cloudflare_account_token.apt.value)

    # ASCII armor にした秘密鍵 (gpg --export-secret-keys --armor と同じ形)。パスフレーズで鍵がかかっている
    APT_SIGNING_KEY            = gpg_key_pair.apt_signing[local.apt_signing_key].private_key
    APT_SIGNING_KEY_PASSPHRASE = random_password.apt_signing[local.apt_signing_key].result
  }

  repository  = local.repository
  environment = github_repository_environment.apt.environment
  secret_name = each.key
  value       = each.value
}
