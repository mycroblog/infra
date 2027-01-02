# mycroblog/mobile の Beta ワークフロー (.github/workflows/beta.yml) が Firebase App Distribution に配布するための認証。
# GitHub Actions の OIDC (Workload Identity Federation) で SA を借用するため、SA の鍵は発行しない。
#
# service/gcp/ci.tf のプールは mycroblog/infra の CI 専用なので、信頼の範囲を広げないようこのプロジェクトに別のプールを作る。
# テスターのグループは provider にリソースがないため、コンソールで管理する (README.md)。

locals {
  github_repository = "mobile"
  # リポジトリ名の変更・再利用対策として ID で照合する
  github_repository_id = "1473348515"
  # immutable subject が有効なため、sub は `repo:<owner>@<owner_id>/<repo>@<repo_id>:...` 形式になる
  github_subject_prefix = "repo:mycroblog@346242925/mobile@${local.github_repository_id}"

  # mycroblog/mobile で手動で作った Environment。main ブランチに限定してある。
  # ここでは Environment 自体は管理せず、変数だけを追加する。署名などの鍵は Secret Manager から読む (service/gcp/mobile-secrets.tf)
  beta_environments = toset(["beta-android", "beta-ios"])

  beta_variables = {
    FIREBASE_WORKLOAD_IDENTITY_PROVIDER = google_iam_workload_identity_pool_provider.github_actions.name
    FIREBASE_SERVICE_ACCOUNT            = google_service_account.app_distribution.email
  }
}

resource "google_service_account" "app_distribution" {
  account_id   = "app-distribution"
  display_name = "Firebase App Distribution (GitHub Actions)"
}

resource "google_project_iam_member" "app_distribution" {
  project = local.project_id
  role    = "roles/firebaseappdistro.admin"
  member  = google_service_account.app_distribution.member
}

resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "github"
  display_name              = "GitHub"
}

resource "google_iam_workload_identity_pool_provider" "github_actions" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-actions"
  display_name                       = "GitHub Actions"

  attribute_mapping = {
    "google.subject" = "assertion.sub"
  }
  attribute_condition = "assertion.repository_id == \"${local.github_repository_id}\""

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

# beta-* の Environment で動くジョブだけが借用できる
resource "google_service_account_iam_member" "app_distribution_github" {
  for_each = local.beta_environments

  service_account_id = google_service_account.app_distribution.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principal://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/subject/${local.github_subject_prefix}:environment:${each.key}"
}

# ワークフローが読む変数。いずれも秘密情報ではない。
# FIREBASE_APP_ID は mycroblog/mobile 側で登録しているため、ここでは管理しない
resource "github_actions_environment_variable" "beta" {
  for_each = {
    for p in setproduct(local.beta_environments, keys(local.beta_variables)) :
    "${p[0]}/${p[1]}" => { environment = p[0], name = p[1] }
  }

  repository    = local.github_repository
  environment   = each.value.environment
  variable_name = each.value.name
  value         = local.beta_variables[each.value.name]
}

# Beta ワークフローが firebase_local.xml に書き出す内容 (firebase.tf)
resource "github_actions_environment_variable" "firebase_local_xml" {
  repository    = local.github_repository
  environment   = "beta-android"
  variable_name = "FIREBASE_LOCAL_XML"
  value         = local.firebase_local_xml
}

# Beta ワークフローが iOS アプリに入れる API キー (firebase.tf)。ないとビルドはクラッシュの記録を送らない
resource "github_actions_environment_variable" "firebase_api_key" {
  repository    = local.github_repository
  environment   = "beta-ios"
  variable_name = "FIREBASE_API_KEY"
  value         = local.firebase_apple_api_key
}
