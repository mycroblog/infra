#!/usr/bin/env python3
"""サーバーのバージョンアップのお知らせを公開し、以前のバージョンのお知らせを取り下げる。

.github/workflows/announce-upgrade.yml から実行する。--refresh-only ではトークンの更新だけを行う。
認証情報は Secret Manager の {"client_id": "...", "refresh_token": "..."} の JSON。
リフレッシュトークンは使うたびに変わるため、更新したらすぐに新しいバージョンとして保存する。
"""

import argparse
import json
import re
import subprocess
import sys
import time
import urllib.parse
import urllib.request

PROJECT = "mycroblog"
RELEASE_URL = "https://github.com/mycroblog/my/releases/tag/v{version}"
TITLE = "mycroblog v{version} has arrived"
# 取り下げる対象はこの形のタイトルだけ。TITLE を変えるときは、公開中のお知らせのタイトルにも一致するようにすること
TITLE_RE = re.compile(r"mycroblog v(\d+\.\d+\.\d+) has arrived")
TEXT = """This server now runs mycroblog v{version}.

See the [release notes on GitHub]({url}) for what changed."""

WAIT_SECONDS = 600
POLL_SECONDS = 10
# 切り替え中は新旧のサーバーが交互に応答しうるため、続けてこの回数だけ新しいバージョンが返るのを待つ
STABLE_COUNT = 3


def request(method, url, *, token=None, body=None, form=None, headers=None):
    headers = {"User-Agent": "mycroblog-infra-announce", "Accept": "application/json", **(headers or {})}
    data = None
    if form is not None:
        data = urllib.parse.urlencode(form).encode()
        headers["Content-Type"] = "application/x-www-form-urlencoded"
    elif body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, data=data, method=method, headers=headers)
    with urllib.request.urlopen(req, timeout=30) as res:
        return json.load(res)


def gcloud(*args, stdin=None):
    cmd = ["gcloud", "secrets", "versions", *args, f"--project={PROJECT}"]
    return subprocess.run(cmd, input=stdin, stdout=subprocess.PIPE, text=True, check=True).stdout.strip()


def mask(value):
    print(f"::add-mask::{value}", flush=True)


def access_token(base, secret):
    """トークンを更新して保存し、アクセストークンを返す。認証情報が未登録なら None。"""
    old = gcloud("list", secret, "--filter=state:enabled", "--sort-by=~createTime", "--limit=1", "--format=value(name)")
    if not old:
        return None
    old = old.rsplit("/", 1)[-1]
    credentials = json.loads(gcloud("access", old, f"--secret={secret}"))
    mask(credentials["refresh_token"])
    tokens = request("POST", f"{base}/oauth/token", form={
        "grant_type": "refresh_token",
        "client_id": credentials["client_id"],
        "refresh_token": credentials["refresh_token"],
    })
    mask(tokens["access_token"])
    mask(tokens["refresh_token"])
    # 保存に失敗しても、新しいトークンを使う前なら 24 時間以内の再実行で同じトークンが返る。古い方は保存できてから破棄する
    credentials["refresh_token"] = tokens["refresh_token"]
    gcloud("add", secret, "--data-file=-", stdin=json.dumps(credentials))
    gcloud("destroy", old, f"--secret={secret}", "--quiet")
    return tokens["access_token"]


def parse(version):
    return tuple(int(n) for n in version.split("."))


def declared_version(path):
    """locals の version。required_providers の version と区別するため、直後に image_digest があるものを探す。"""
    with open(path, encoding="utf-8") as f:
        found = re.findall(r'^\s*version\s*=\s*"(\d+\.\d+\.\d+)"\s*\n\s*image_digest\s*=', f.read(), re.M)
    if len(found) != 1:
        sys.exit(f"::error::{path} の locals.version を特定できません")
    return found[0]


def wait_for(base, expected):
    """サーバーが expected 以降のバージョンで応答するのを待ち、そのバージョンを返す。"""
    deadline = time.monotonic() + WAIT_SECONDS
    last, count = None, 0
    while True:
        try:
            version = request("GET", f"{base}/api/v1/instance")["version"].removeprefix("v")
        except (OSError, ValueError, KeyError) as e:
            version = f"({e})"
        count = count + 1 if version == last else 1
        last = version
        if re.fullmatch(r"\d+\.\d+\.\d+", version) and parse(version) >= parse(expected):
            if count >= STABLE_COUNT:
                return version
        if time.monotonic() >= deadline:
            sys.exit(f"::error::{base} が v{expected} になりません (最後の応答: {version})")
        time.sleep(POLL_SECONDS)


def announcements(base, token):
    cursor = None
    while True:
        query = {"limit": 40, **({"cursor": cursor} if cursor else {})}
        page = request("GET", f"{base}/api/v1/admin/announcements?{urllib.parse.urlencode(query)}", token=token)
        yield from page["items"]
        cursor = page.get("next_cursor")
        if not cursor:
            return


def announce(base, token, version):
    ours = [(m[1], a) for a in announcements(base, token) if (m := TITLE_RE.fullmatch(a["title"]))]
    # 手で取り下げたものを公開し直さないよう、状態によらず同じバージョンのお知らせがあれば公開しない
    if any(v == version for v, _ in ours):
        print(f"v{version} のお知らせは公開済みです")
    else:
        url = RELEASE_URL.format(version=version)
        request("POST", f"{base}/api/v1/admin/announcements", token=token, body={
            "title": TITLE.format(version=version),
            "text": TEXT.format(version=version, url=url),
            "publish": True,
        }, headers={"Idempotency-Key": f"announce-upgrade-v{version}"})
        print(f"v{version} のお知らせを公開しました")
    for v, a in ours:
        if v != version and a["state"] == "published":
            request("POST", f"{base}/api/v1/admin/announcements/{a['id']}/withdraw", token=token)
            print(f"v{v} のお知らせを取り下げました")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", required=True)
    parser.add_argument("--secret", required=True)
    parser.add_argument("--version-file", required=True)
    parser.add_argument("--refresh-only", action="store_true")
    args = parser.parse_args()
    base = f"https://{args.host}"

    version = None if args.refresh_only else wait_for(base, declared_version(args.version_file))
    token = access_token(base, args.secret)
    if token is None:
        print(f"::warning::{args.secret} に認証情報が登録されていないため、何もしません (README.md を参照)")
    elif version:
        announce(base, token, version)


if __name__ == "__main__":
    main()
