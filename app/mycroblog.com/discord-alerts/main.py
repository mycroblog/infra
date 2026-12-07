"""SNS に届いた CloudWatch アラームの通知を Discord の Webhook に投稿する (discord.tf)。"""

import datetime
import json
import os
import urllib.parse
import urllib.request

COLORS = {"ALARM": 0xE74C3C, "OK": 0x2ECC71, "INSUFFICIENT_DATA": 0x95A5A6}

# Discord は既定の Python-urllib の User-Agent を拒むことがある
USER_AGENT = "mycroblog-infra-discord-alerts (https://github.com/mycroblog/infra, 1)"


def handler(event, context):
    for record in event["Records"]:
        post(embed(record["Sns"]))


def embed(sns):
    try:
        alarm = json.loads(sns["Message"])
    except ValueError:
        alarm = None

    if not isinstance(alarm, dict) or "AlarmName" not in alarm:
        return {
            "title": (sns.get("Subject") or "SNS notification")[:256],
            "description": sns["Message"][:4096],
        }

    state = alarm.get("NewStateValue", "")
    region = alarm.get("AlarmArn", "::::").split(":")[3]
    name = alarm["AlarmName"]
    # AlarmDescription は "Severity: <severity>. Runbook: <url>" (mycroblog/my の monitoring-aws)
    description = "\n\n".join(
        s for s in [alarm.get("NewStateReason"), alarm.get("AlarmDescription")] if s
    )
    return {
        "title": f"[{state}] {name}"[:256],
        "url": f"https://{region}.console.aws.amazon.com/cloudwatch/home?region={region}"
        f"#alarmsV2:alarm/{urllib.parse.quote(name, safe='')}",
        "description": description[:4096],
        "color": COLORS.get(state, COLORS["INSUFFICIENT_DATA"]),
        "timestamp": timestamp(alarm.get("StateChangeTime")),
    }


def timestamp(value):
    # CloudWatch は "2026-12-07T13:00:00.000+0000" の形式で送る。Discord が読める ISO 8601 に直す
    try:
        return datetime.datetime.fromisoformat(value).isoformat()
    except (TypeError, ValueError):
        return None


def post(embed):
    body = json.dumps({"embeds": [embed], "allowed_mentions": {"parse": []}}).encode()
    request = urllib.request.Request(
        os.environ["DISCORD_WEBHOOK_URL"],
        data=body,
        headers={"Content-Type": "application/json", "User-Agent": USER_AGENT},
    )
    # 失敗したら例外で終わる。SNS からの非同期呼び出しは Lambda が再試行する
    with urllib.request.urlopen(request, timeout=10):
        pass
