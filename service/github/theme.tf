# mycroblog/theme
resource "github_repository" "theme" {
  name         = "theme"
  description  = "Themes for mycroblog servers, and the site that previews them"
  homepage_url = "https://themes.mycroblog.dev"
  topics       = ["mycroblog", "themes", "design-tokens", "accessibility", "wcag"]
  visibility   = "public"

  has_issues      = true
  has_projects    = false
  has_wiki        = false
  has_discussions = false

  allow_merge_commit     = true
  allow_squash_merge     = true
  allow_rebase_merge     = true
  allow_auto_merge       = true
  allow_update_branch    = false
  delete_branch_on_merge = true

  merge_commit_title          = "MERGE_MESSAGE"
  merge_commit_message        = "PR_TITLE"
  squash_merge_commit_title   = "COMMIT_OR_PR_TITLE"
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

resource "github_repository_vulnerability_alerts" "theme" {
  repository = github_repository.theme.name
  enabled    = true
}

resource "github_repository_dependabot_security_updates" "theme" {
  repository = github_repository.theme.name
  enabled    = false

  depends_on = [github_repository_vulnerability_alerts.theme]
}
