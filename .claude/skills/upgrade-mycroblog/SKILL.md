---
name: upgrade-mycroblog
description: rc.mycroblog.dev と mycroblog.com の mycroblog (mycroblog/my) を新しいリリースに上げる。イメージとモジュールの ref を揃えて更新し、PR を作って CI と plan を確かめ、問題がなければマージして apply を見届けるまで自動で行う。「v0.2.1 に更新」「mycroblog を最新にして」などで使う。
argument-hint: "[version (例: v0.2.1)。省略すると最新のリリース]"
---

# mycroblog のアップグレード

rc.mycroblog.dev (`app/rc.mycroblog.dev/main.tf`) と mycroblog.com (`app/mycroblog.com/mycroblog.tf`) を
mycroblog/my のリリースに上げる。**ユーザーへの確認なしに PR の作成・マージまで進めてよい** (ユーザーが許可済み)。
ただし下の「止まる条件」に当たったら、マージせずに理由を報告して判断を仰ぐ。

main へのマージで `.github/workflows/tofu.yml` の apply が走り、本番が更新される。マージは取り消せない操作なので、
止まる条件は省略せず全部確かめること。

## 1. リリースを調べる

- 対象: 引数のバージョン。なければ `gh release view -R mycroblog/my --json tagName -q .tagName` の最新 (prerelease・draft は対象外)。
- 現在のバージョンは両ファイルの `locals.version`。両者が違う、または対象以下なら止まって報告する。
- リリースノート: `gh release view <tag> -R mycroblog/my --json body -q .body`
- イメージの digest: リリースの asset `image-digest.txt` (`gh release download <tag> -R mycroblog/my -p image-digest.txt -D <scratchpad の空ディレクトリ>`)。
  ノート末尾の Container image の digest と一致することも確かめる。
- モジュールの差分: `gh api repos/mycroblog/my/compare/<旧tag>...<新tag> --paginate -q '.files[].filename' | grep '^deploy/opentofu'`。
  `.tf` の変更は patch を読み、使っているモジュール (mycroblog-aws, mycroblog-gcp, modules/internal/db-neon とその中で呼ばれる internal モジュール)
  の入力 (variable)・出力・`settings.json` の必須項目が変わっていないか確かめる。

## 2. 変更する

両ファイルで次の 3 つを新しいリリースに揃える (ref と image.version は必ず同じリリース):

- `locals.version` (先頭の `v` なし)
- `locals.image_digest`
- `module "mycroblog"` と `module "db"` の `source` の `?ref=vX.Y.Z`

`app/rc.mycroblog.dev/billing-neon.tf` の `my-billing-neon` は別リポジトリ (mycroblog/plugin) のイメージなので触らない。
リリースがデータを消す (`-allow-destructive` が必要) 場合は止まる (下記)。`upgrade.allow_destructive_for` を自分で足さない。

`tofu fmt -check -recursive` が通ることを確かめる。

## 3. PR を作る

- ブランチ: `feat/upgrade-vX.Y.Z` (main から)
- コミット (英語、Conventional Commits): `feat: upgrade rc.mycroblog.dev and mycroblog.com to vX.Y.Z`。
  本文に、モジュールの差分の要約とアップグレード手順・スキーマ変更の有無を書く。
- PR のタイトルはコミットと同じ。本文は日本語で、過去の例 (`gh pr view 102`) に倣い「概要 / 変更内容 / アップグレード」を書く。
  アップグレードの節には Breaking changes・Data upgrade steps・手作業・スキーマ変更の有無と、`tofu init -upgrade` が要ることを書く。
- push して `gh pr create`。

## 4. CI と plan を確かめる

`gh pr checks <番号> --watch` で待つ。`changes`・`fmt`・`plan (app/...)`・`ci` が全部 success であること。

plan は PR のコメント (`<!-- tofu-plan:app/... -->` で始まるもの) に出る。両インスタンスについて読み、
変更がイメージの更新に伴うもの (Cloud Run のサービス・マイグレーションジョブ、ECS のタスク定義・サービス・マイグレーションのタスク、
migrate.sh を呼ぶ terraform_data/null_resource など) と、リリースのモジュール差分で説明できるものだけであることを確かめる。

## 5. 止まる条件 (マージしない)

どれかに当たったら、PR はそのまま残してマージせず、該当箇所を引用して報告する:

- リリースノートの Breaking changes (Settings / Client API / Schema contract / Commits marked `!`) が「None」でない
- Data upgrade steps・To do by hand が「None」でない、またはスキーマ変更がテーブル・列・データを消す / 型を変える
- アップグレード元の条件 (Upgrade from) を現在のバージョンが満たさない
- 使っているモジュールの入力・出力・必須設定が変わり、このリポジトリ側の変更が要る
- CI のどれかが失敗した、または plan が `❌ Failed`
- plan に destroy・replace (`-/+`, `+/-`) が含まれ、それがイメージ更新とモジュール差分で説明できない。
  特にデータベース (Neon のプロジェクト・ブランチ・ロール)、secret、KMS/KEK、バケット、DNS の destroy・replace は必ず止まる
- その他、リリースノートやモジュール差分に判断の要る記述がある

## 6. マージして apply を見届ける

止まる条件に当たらなければ `gh pr merge <番号> --merge` でマージする (このリポジトリは merge commit で取り込んでいる)。
ブランチはマージ時に自動で消える。

マージ後、main の push で走る OpenTofu ワークフローの apply を待つ:

```sh
gh run list -R mycroblog/infra --workflow tofu.yml --branch main --event push -L 1 --json databaseId,headSha
gh run watch <run id> --exit-status
```

`headSha` がマージコミットであることを確かめてから watch する。apply が失敗したら、ログ (`gh run view <run id> --log-failed`) から
原因を調べて報告する。apply を再実行したり、手で直す変更を main に入れたりはせず、ユーザーの判断を待つ
(mycroblog はマイグレーションが失敗すると前のリビジョンのまま止まる)。

## 7. 報告

最後に、上げたバージョン、PR、apply の結果、リリースの主な変更 (運用者向け) を短くまとめる。
