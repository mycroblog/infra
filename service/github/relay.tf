# mycroblog/relay
import {
  to = github_repository.relay
  id = "relay"
}

resource "github_repository" "relay" {
  name         = "relay"
  description  = "ActivityPub relay that passes public posts between fediverse servers, from one machine with SQLite to many processes with PostgreSQL"
  homepage_url = "https://relay.mycroblog.com"
  topics       = ["mycroblog", "activitypub", "activitypub-relay", "fediverse", "golang", "selfhosted"]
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
  to = github_repository_vulnerability_alerts.relay
  id = "relay"
}

resource "github_repository_vulnerability_alerts" "relay" {
  repository = github_repository.relay.name
  enabled    = true
}

import {
  to = github_repository_dependabot_security_updates.relay
  id = "relay"
}

resource "github_repository_dependabot_security_updates" "relay" {
  repository = github_repository.relay.name
  enabled    = false

  depends_on = [github_repository_vulnerability_alerts.relay]
}
