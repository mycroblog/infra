# mycroblog/schemycro
resource "github_repository" "schemycro" {
  name         = "schemycro"
  description  = "Declarative schema management for SQLite and PostgreSQL in Go"
  homepage_url = "https://pkg.go.dev/github.com/mycroblog/schemycro"
  topics       = ["golang", "database-schema", "schema-migration", "declarative", "postgresql", "sqlite"]
  visibility   = "public"

  has_issues      = true
  has_projects    = false
  has_wiki        = false
  has_discussions = false

  allow_merge_commit     = false
  allow_squash_merge     = true
  allow_rebase_merge     = false
  allow_auto_merge       = true
  allow_update_branch    = false
  delete_branch_on_merge = true

  merge_commit_title          = "MERGE_MESSAGE"
  merge_commit_message        = "PR_TITLE"
  squash_merge_commit_title   = "PR_TITLE"
  squash_merge_commit_message = "COMMIT_MESSAGES"

  security_and_analysis {
    secret_scanning {
      status = "disabled"
    }
    secret_scanning_push_protection {
      status = "disabled"
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "github_repository_vulnerability_alerts" "schemycro" {
  repository = github_repository.schemycro.name
  enabled    = true
}

resource "github_repository_dependabot_security_updates" "schemycro" {
  repository = github_repository.schemycro.name
  enabled    = true

  depends_on = [github_repository_vulnerability_alerts.schemycro]
}
