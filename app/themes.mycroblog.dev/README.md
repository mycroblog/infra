# themes.mycroblog.dev

mycroblog/theme のテーマカタログです。Worker `mycroblog-themes` は mycroblog/theme の GitHub Actions が `main` から `wrangler deploy` し (`deploy/deploy.sh`)、ここではその置き場所と認証情報を管理します。

| リソース | 中身 |
|---|---|
| Custom Domain `themes.mycroblog.dev` | Worker `mycroblog-themes` に紐づける |
| R2 バケット `mycroblog-themes` | 非公開 (r2.dev も無効)。Worker がバインディングで読むスクリーンショット (`shots/`) |
| API トークン | Workers Scripts と Workers R2 Storage の編集。アカウント単位 |
| mycroblog/theme の Environment `production` | `main` だけが使える。Variable `CLOUDFLARE_ACCOUNT_ID` と Secret `CLOUDFLARE_API_TOKEN` |

## 必要な権限

- CI の Cloudflare トークン: apply 用に R2 の編集と Account API Tokens の編集、plan 用にそれぞれの読み取り (app/plugins.mycroblog.dev と同じ)
- GitHub App: apply 用に Environments・Secrets・Variables の書き込み

## トークンの作り直し

```sh
tofu apply -replace=cloudflare_account_token.deploy
```
