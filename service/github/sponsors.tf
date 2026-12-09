# mycroblog/sponsors
import {
  to = github_repository.sponsors
  id = "sponsors"
}

resource "github_repository" "sponsors" {
  name       = "sponsors"
  visibility = "private"

  has_issues      = true
  has_projects    = false
  has_wiki        = false
  has_discussions = true

  allow_merge_commit     = true
  allow_squash_merge     = true
  allow_rebase_merge     = true
  allow_auto_merge       = false
  allow_update_branch    = false
  delete_branch_on_merge = false

  merge_commit_title          = "MERGE_MESSAGE"
  merge_commit_message        = "PR_TITLE"
  squash_merge_commit_title   = "COMMIT_OR_PR_TITLE"
  squash_merge_commit_message = "COMMIT_MESSAGES"

  # private リポジトリでは GitHub Advanced Security が無いため security_and_analysis は設定できない

  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = github_repository_vulnerability_alerts.sponsors
  id = "sponsors"
}

resource "github_repository_vulnerability_alerts" "sponsors" {
  repository = github_repository.sponsors.name
  enabled    = false
}

import {
  to = github_repository_dependabot_security_updates.sponsors
  id = "sponsors"
}

resource "github_repository_dependabot_security_updates" "sponsors" {
  repository = github_repository.sponsors.name
  enabled    = false

  depends_on = [github_repository_vulnerability_alerts.sponsors]
}
