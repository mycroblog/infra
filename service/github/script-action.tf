# mycroblog/script-action
# vulnerability alerts、secret scanning、main の ruleset は OpenTofu では管理せず、gh で設定している
import {
  to = github_repository.script_action
  id = "script-action"
}

resource "github_repository" "script_action" {
  name        = "script-action"
  description = "GitHub Action that runs JavaScript with a client of a mycroblog server's API"
  topics      = ["mycroblog", "fediverse", "github-actions"]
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

  lifecycle {
    prevent_destroy = true
    # secret scanning と push protection は OpenTofu では管理しない (gh で設定する)
    ignore_changes = [security_and_analysis]
  }
}

import {
  to = github_repository_dependabot_security_updates.script_action
  id = "script-action"
}

resource "github_repository_dependabot_security_updates" "script_action" {
  repository = github_repository.script_action.name
  enabled    = false
}
