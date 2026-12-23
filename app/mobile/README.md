# app/mobile

[mycroblog/mobile](https://github.com/mycroblog/mobile) の Firebase (Android の通知に使う FCM と、ベータ版の配布に使う App Distribution) を管理します。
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

## 証明書と鍵

署名用の証明書、プロビジョニングプロファイル、keystore、APNs と App Store Connect のキー、FCM の鍵は、`mycroblog` プロジェクトの Secret Manager (`mobile-*`) に置きます。mycroblog/mobile の Environment `beta-ios`、`beta-android`、`relay` のジョブは、それぞれ自分の分だけを読めます。一覧と登録の手順は `service/gcp/mobile-secrets.tf` にあります。
