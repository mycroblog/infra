# app/mobile

[mycroblog/mobile](https://github.com/mycroblog/mobile) の Firebase (Android の通知に使う FCM と、Android / iOS アプリの登録) を管理します。
プロジェクト `mycroblog-mobile-7316` 自体は `service/gcp/mobile.tf` で作成しています。先に `service/gcp` を apply してください。

## Android アプリの設定

apply した後、mycroblog/mobile のチェックアウトに設定を書き出します (このファイルは Git の管理外です)。

```sh
tofu output -raw firebase_local_xml > ../../../mobile/app/and/app/src/main/res/values/firebase_local.xml
```

## 中継サーバーの鍵

中継サーバー (`mobile-relay`) は、SA `push-relay` の JSON の鍵を Worker の秘密 `FCM_SERVICE_ACCOUNT` から読みます。
組織ポリシー `iam.managed.disableServiceAccountKeyCreation` で鍵の発行を禁止しているため、発行するにはこのプロジェクトを例外にする必要があります。

```sh
key=$(mktemp)
gcloud iam service-accounts keys create "$key" --project=mycroblog-mobile-7316 \
  --iam-account=push-relay@mycroblog-mobile-7316.iam.gserviceaccount.com
(cd ../../../mobile/relay && bunx wrangler secret put FCM_SERVICE_ACCOUNT < "$key")
rm "$key"
```
