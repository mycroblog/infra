# Google Cloud からの重要な通知 (セキュリティの勧告、障害、対応の要る更新、停止、請求、規約、サービスの変更) の宛先。
# 組織に設定すると配下のプロジェクトすべてに引き継がれる。個人ではなく組織の管理者のグループに送る。
# グループは外部 (Google) からの投稿を受け付けること。メンバーしか投稿できないと通知が届かない。
#
# CI の SA はプロジェクト単位の権限しか持たないため、組織の管理者が事前に以下を手動で実行すること (rc.tf と同じ)。
#   gcloud organizations add-iam-policy-binding 293072108464 \
#     --member=serviceAccount:tofu-apply@mycroblog.iam.gserviceaccount.com --role=roles/essentialcontacts.admin
#   gcloud organizations add-iam-policy-binding 293072108464 \
#     --member=serviceAccount:tofu-plan@mycroblog.iam.gserviceaccount.com --role=roles/essentialcontacts.viewer

resource "google_project_service" "essentialcontacts" {
  service            = "essentialcontacts.googleapis.com"
  disable_on_destroy = false
}

resource "google_essential_contacts_contact" "organization_admins" {
  parent       = "organizations/${local.organization_id}"
  email        = "gcp-organization-admins@mycroblog.dev"
  language_tag = "ja"
  notification_category_subscriptions = [
    "TECHNICAL",
    "SECURITY",
    "SUSPENSION",
    "BILLING",
    "LEGAL",
    "PRODUCT_UPDATES",
  ]

  depends_on = [google_project_service.essentialcontacts]
}

# 手動で作成済み (2026-12-09)。apply 後に消す
import {
  to = google_essential_contacts_contact.organization_admins
  id = "organizations/293072108464/contacts/0"
}
