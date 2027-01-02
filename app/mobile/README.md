# app/mobile

[mycroblog/mobile](https://github.com/mycroblog/mobile) の Firebase (Android の通知に使う FCM、ベータ版の配布に使う App Distribution、クラッシュの記録を受け取る Crashlytics) を管理します。
プロジェクト `mycroblog-mobile-7316` 自体は `service/gcp/mobile.tf` で作成しています。先に `service/gcp` を apply してください。

## Android アプリの設定

apply した後、mycroblog/mobile のチェックアウトに設定を書き出します (このファイルは Git の管理外です)。

```sh
tofu output -raw firebase_local_xml > ../../../mobile/app/and/app/src/main/res/values/firebase_local.xml
```

## 中継サーバーの鍵

中継サーバー (`mobile-relay`) は、mycroblog/mobile の Relay ワークフローがデプロイします。
ワークフローは、FCM と APNs の鍵を `mycroblog` プロジェクトの Secret Manager から読み、Worker の秘密として登録します。

FCM の鍵は SA `push-relay` の JSON の鍵で、`mobile-fcm-service-account` に登録します。
組織ポリシー `iam.managed.disableServiceAccountKeyCreation` で鍵の発行を禁止していますが、このプロジェクトは `service/gcp/mobile.tf` で例外にしています。

```sh
key=$(mktemp)
gcloud iam service-accounts keys create "$key" --project=mycroblog-mobile-7316 \
  --iam-account=push-relay@mycroblog-mobile-7316.iam.gserviceaccount.com &&
  gcloud secrets versions add mobile-fcm-service-account --project=mycroblog --data-file="$key"
rm "$key"
```

APNs の鍵は `mobile-apns-key` (.p8) と `mobile-apns-key-id` に登録します。production で `dev.mycroblog.app` に送れる鍵が必要です。

鍵を変えたら、Relay ワークフローを実行して Worker に反映します。

## ベータ版の配布

mycroblog/mobile の Beta ワークフローは、OIDC で SA `app-distribution` を借用して Firebase App Distribution に配布します (`distribution.tf`)。鍵は要りません。

テスターは [Firebase コンソール](https://console.firebase.google.com/project/mycroblog-mobile-7316/appdistribution) で管理します。このリポジトリは公開なので、テスターのメールアドレスをコードや PR に書かないでください。最初に以下を行います。

1. App Distribution の画面で Android と iOS のアプリをそれぞれ選び、「開始」が表示されたら押します。
2. 「テスターとグループ」でグループを追加します。エイリアスは、ワークフローが指定している `internal` にします。
3. グループにテスターを追加します。

### 外部のテスター

[mobile.mycroblog.dev/beta](https://mobile.mycroblog.dev/beta) で申し込んだ人は、管理ページ `testers.mycroblog.dev` で承認すると、TestFlight か Firebase のグループに自動で入ります。
申し込みを入れる D1 のデータベース、管理ページの Cloudflare Access、招待用の SA を `testers.tf` で管理します。管理ページを開けるのは、`members.yaml` で `github_role: admin` の人だけです。

次のものは、provider にリソースがないか、値を state に残さないため、手動で用意します。

1. Firebase コンソールの「テスターとグループ」で、エイリアスが `external` のグループを追加します。
2. SA `tester-invitations` の鍵を発行して登録します。

   ```sh
   key=$(mktemp)
   gcloud iam service-accounts keys create "$key" --project=mycroblog-mobile-7316 \
     --iam-account=tester-invitations@mycroblog-mobile-7316.iam.gserviceaccount.com &&
     gcloud secrets versions add mobile-testers-firebase-service-account --project=mycroblog --data-file="$key"
   rm "$key"
   ```

3. App Store Connect で、App Manager の権限のチームキーをこのページ専用に作り、`mobile-testers-asc-key` (.p8) と `mobile-testers-asc-key-id` に登録します。

サイトと管理ページは、mycroblog/mobile の Site ワークフローがデプロイします (`site.tf`)。鍵を変えたら、このワークフローを実行して Worker に反映します。

Zero Trust のチームは、apply より先に Cloudflare のダッシュボードで作っておきます。
Cloudflare の API トークンには、D1 と Access: Apps and Policies の権限が必要です (`cloudflare-api-token-apply` は Edit、`cloudflare-api-token-plan` は Read)。

## Google Play へのアップロード

mycroblog/mobile の Beta ワークフローは、OIDC で SA `play-upload` を借用して Google Play の内部テストにアップロードします (`play.tf`)。鍵は要りません。

Google Play の権限は IAM では付けられないため、最初に Play Console の「ユーザーと権限」で `play-upload@mycroblog-mobile-7316.iam.gserviceaccount.com` を招待し、
アプリ `mycroblog` のテスト版をリリースする権限を付けます。

## ストアの状態の投稿

mycroblog/mobile の Announce ワークフローは、App Store Connect と Google Play の審査と公開の状態を読み、`@mobile@mycroblog.com` として投稿します (`announce.tf`)。
SA `play-upload` と、Beta ワークフローと同じ App Store Connect のキーを使うため、新しい鍵は要りません。
アカウントとアプリの用意は、mycroblog/mobile の [CONTRIBUTING.md](https://github.com/mycroblog/mobile/blob/main/CONTRIBUTING.md) にあります。アカウントのメールアドレスは `mobile@mycroblog.dev` です。

## 証明書と鍵

署名用の証明書、プロビジョニングプロファイル、keystore、APNs と App Store Connect のキー、FCM の鍵、テスターを招待する鍵は、`mycroblog` プロジェクトの Secret Manager (`mobile-*`) に置きます。mycroblog/mobile の Environment `beta-ios`、`beta-android`、`relay`、`site`、`announce` のジョブは、それぞれ自分の分だけを読めます。一覧と登録の手順は `service/gcp/mobile-secrets.tf` にあります。
