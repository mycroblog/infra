# mycroblog/mobile
import {
  to = github_repository.mobile
  id = "mobile"
}

resource "github_repository" "mobile" {
  name       = "mobile"
  visibility = "public"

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

import {
  to = github_repository_vulnerability_alerts.mobile
  id = "mobile"
}

resource "github_repository_vulnerability_alerts" "mobile" {
  repository = github_repository.mobile.name
  enabled    = true
}

import {
  to = github_repository_dependabot_security_updates.mobile
  id = "mobile"
}

resource "github_repository_dependabot_security_updates" "mobile" {
  repository = github_repository.mobile.name
  enabled    = false

  depends_on = [github_repository_vulnerability_alerts.mobile]
}
