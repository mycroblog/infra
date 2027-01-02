# mycroblog/mobile の Announce ワークフロー (.github/workflows/announce.yml) が、両ストアの審査と公開の状態を読み、
# @mobile@mycroblog.com として投稿するための設定。
# 投稿の認証は mycroblog/auth-action で行うため、サーバーのトークンはどこにも置かない。
# App Store Connect の鍵は Secret Manager から読む (service/gcp/mobile-secrets.tf)

# main からのジョブだけが使えるようにする。サーバーの Trust Policy もこの Environment を条件にする
resource "github_repository_environment" "announce" {
  repository  = local.github_repository
  environment = "announce"

  deployment_branch_policy {
    protected_branches     = false
    custom_branch_policies = true
  }
}

resource "github_repository_environment_deployment_policy" "announce_main" {
  repository     = local.github_repository
  environment    = github_repository_environment.announce.environment
  branch_pattern = "main"
}

# リリースの状態を読むために、アップロード用の SA (play.tf) を借用する
resource "google_service_account_iam_member" "play_upload_announce" {
  service_account_id = google_service_account.play_upload.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principal://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/subject/${local.github_subject_prefix}:environment:${github_repository_environment.announce.environment}"
}

resource "github_actions_environment_variable" "announce" {
  for_each = {
    FIREBASE_WORKLOAD_IDENTITY_PROVIDER = google_iam_workload_identity_pool_provider.github_actions.name
    PLAY_SERVICE_ACCOUNT                = google_service_account.play_upload.email
  }

  repository    = local.github_repository
  environment   = github_repository_environment.announce.environment
  variable_name = each.key
  value         = each.value
}
