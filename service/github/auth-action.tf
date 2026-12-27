# mycroblog/auth-action
import {
  to = github_repository.auth_action
  id = "auth-action"
}

resource "github_repository" "auth_action" {
  name        = "auth-action"
  description = "GitHub Action that gets a short-lived access token of a mycroblog server, without a stored secret"
  topics      = ["mycroblog", "fediverse", "github-actions", "oidc"]
  visibility  = "public"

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
      status = "enabled"
    }
  }

  lifecycle {
    prevent_destroy = true
    # push protection は OpenTofu では管理しない。書かないだけでは plan に差分が出続けるため無視する
    ignore_changes = [security_and_analysis[0].secret_scanning_push_protection]
  }
}

import {
  to = github_repository_vulnerability_alerts.auth_action
  id = "auth-action"
}

resource "github_repository_vulnerability_alerts" "auth_action" {
  repository = github_repository.auth_action.name
  enabled    = true
}

import {
  to = github_repository_dependabot_security_updates.auth_action
  id = "auth-action"
}

resource "github_repository_dependabot_security_updates" "auth_action" {
  repository = github_repository.auth_action.name
  enabled    = false

  depends_on = [github_repository_vulnerability_alerts.auth_action]
}
