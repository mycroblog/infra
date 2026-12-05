# IAM Identity Center のユーザー・グループ・許可セットを members.yaml から同期する。
# ID ソースは Google (mycroblog.dev) の SAML。SCIM はグループを同期できないため使わず、ここで作成する。
# SAML の Name ID (Primary email) と照合するため、ユーザー名は google_account にする。
locals {
  # members.yaml の aws- で始まるリストを Identity Center のグループにする
  identity_center_groups = toset([for list in local.directory.lists : list if startswith(list, "aws-")])

  # GitHub login => メンバー。aws- のリストに所属するメンバーのみ
  identity_center_users = {
    for login, member in local.directory.members : login => member
    if length(setintersection(member.lists, local.identity_center_groups)) > 0
  }

  identity_center_group_memberships = merge([
    for login, member in local.identity_center_users : {
      for list in member.lists : "${list}/${login}" => {
        group = list
        user  = login
      } if contains(local.identity_center_groups, list)
    }
  ]...)

  # 許可セット => AWS 管理ポリシー
  permission_sets = {
    AdministratorAccess = {
      session_duration = "PT1H"
      managed_policies = ["arn:aws:iam::aws:policy/AdministratorAccess"]
    }
  }

  # グループ・許可セット・アカウントの割り当て
  account_assignments = {
    "aws-administrator/AdministratorAccess/management" = {
      group          = "aws-administrator"
      permission_set = "AdministratorAccess"
      account_id     = local.management_account_id
    }
  }

  identity_store_id   = one(data.aws_ssoadmin_instances.this.identity_store_ids)
  identity_center_arn = one(data.aws_ssoadmin_instances.this.arns)
  permission_set_policy = merge([
    for name, ps in local.permission_sets : {
      for policy in ps.managed_policies : "${name}/${policy}" => {
        permission_set = name
        policy         = policy
      }
    }
  ]...)
}

data "aws_ssoadmin_instances" "this" {}

resource "aws_identitystore_user" "member" {
  for_each = local.identity_center_users

  identity_store_id = local.identity_store_id
  user_name         = lower(each.value.google_account)
  display_name      = each.key

  # 氏名は公開リポジトリに置かないため、作成時は GitHub login を入れ、以降はコンソールでの変更を優先する
  name {
    given_name  = each.key
    family_name = each.key
  }

  emails {
    value   = lower(each.value.google_account)
    type    = "work"
    primary = true
  }

  lifecycle {
    ignore_changes = [name]
  }
}

resource "aws_identitystore_group" "list" {
  for_each = local.identity_center_groups

  identity_store_id = local.identity_store_id
  display_name      = each.key
  description       = "${each.key}@mycroblog.dev (members.yaml)"
}

resource "aws_identitystore_group_membership" "member" {
  for_each = local.identity_center_group_memberships

  identity_store_id = local.identity_store_id
  group_id          = aws_identitystore_group.list[each.value.group].group_id
  member_id         = aws_identitystore_user.member[each.value.user].user_id
}

resource "aws_ssoadmin_permission_set" "this" {
  for_each = local.permission_sets

  instance_arn     = local.identity_center_arn
  name             = each.key
  session_duration = each.value.session_duration
}

resource "aws_ssoadmin_managed_policy_attachment" "this" {
  for_each = local.permission_set_policy

  instance_arn       = local.identity_center_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.value.permission_set].arn
  managed_policy_arn = each.value.policy
}

resource "aws_ssoadmin_account_assignment" "this" {
  for_each = local.account_assignments

  instance_arn       = local.identity_center_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.value.permission_set].arn
  principal_type     = "GROUP"
  principal_id       = aws_identitystore_group.list[each.value.group].group_id
  target_type        = "AWS_ACCOUNT"
  target_id          = each.value.account_id
}

# 初期設定でコンソールから作成したもの
import {
  to = aws_identitystore_user.member["rosylilly"]
  id = "d-95679d7e29/a7146a88-e0b1-70da-58d1-b46f04b6bf7e"
}

import {
  to = aws_identitystore_group.list["aws-administrator"]
  id = "d-95679d7e29/d7748a28-6021-70c4-7cb8-0fa288982745"
}

import {
  to = aws_identitystore_group_membership.member["aws-administrator/rosylilly"]
  id = "d-95679d7e29/37648a48-c041-707d-f38a-5144d9e2ac96"
}

import {
  to = aws_ssoadmin_permission_set.this["AdministratorAccess"]
  id = "arn:aws:sso:::permissionSet/ssoins-7758b9500ed3dcac/ps-77583e9d922a81fc,arn:aws:sso:::instance/ssoins-7758b9500ed3dcac"
}

import {
  to = aws_ssoadmin_managed_policy_attachment.this["AdministratorAccess/arn:aws:iam::aws:policy/AdministratorAccess"]
  id = "arn:aws:iam::aws:policy/AdministratorAccess,arn:aws:sso:::permissionSet/ssoins-7758b9500ed3dcac/ps-77583e9d922a81fc,arn:aws:sso:::instance/ssoins-7758b9500ed3dcac"
}

import {
  to = aws_ssoadmin_account_assignment.this["aws-administrator/AdministratorAccess/management"]
  id = "d7748a28-6021-70c4-7cb8-0fa288982745,GROUP,787286314396,AWS_ACCOUNT,arn:aws:sso:::permissionSet/ssoins-7758b9500ed3dcac/ps-77583e9d922a81fc,arn:aws:sso:::instance/ssoins-7758b9500ed3dcac"
}
