"""도구 실행 결과에서 키·토큰을 가린다 (output-secret-filter.sh 가 실행).

stdin 의 tool_response 안 문자열을 모양은 그대로 두고 가려서
hookSpecificOutput.updatedToolOutput 으로 돌려준다. 가릴 것이 없으면 아무것도 출력하지 않는다.

STRICT 는 형식이 확실한 키라 항상 가린다. LOOSE 는 `password=form.value` 같은 일반 코드도
걸리므로 원격 세션(OPENCLAW_SESSION_ID)에서만 가린다.
"""
import base64
import json
import os
import re
import sys
import urllib.parse
from datetime import datetime

MASK = "***MASKED***"

STRICT = {
    "OpenAI/Anthropic Key": r"\bsk-[a-zA-Z0-9_-]{20,}\b",
    "AWS Access Key": r"\bAKIA[A-Z0-9]{16,}\b",
    "Slack Token": r"\bxox[bp]-[a-zA-Z0-9-]{20,}\b",
    "GitHub Token": r"\bgh[psou]_[a-zA-Z0-9]{36,}\b",
    "GitLab PAT": r"\bglpat-[a-zA-Z0-9_-]{20,}\b",
    "NPM Token": r"\bnpm_[a-zA-Z0-9]{36,}\b",
    # 값이 $VAR, <자리표시자>, {템플릿}, process.env 같은 코드면 비밀값이 아니다
    "Env Secret": r"\b(?:AWS_SECRET_ACCESS_KEY|OPENAI_API_KEY|ANTHROPIC_API_KEY|TELEGRAM_BOT_TOKEN"
                  r"|GITHUB_TOKEN|SUPABASE_SERVICE_ROLE_KEY)=[\"']?(?!(?:process|os|import)\.)[^\s\"'$<{\\]{20,}",
    "Private Key": r"-----BEGIN (?:[A-Z]+ )?PRIVATE KEY-----(?:(?:\\n|\\r|\s)*[A-Za-z0-9+/=]{16,})+",
}

LOOSE = {
    "Bearer Token": r"(?i)\bBearer\s+[a-zA-Z0-9_.-]{20,}\b",
    "Token Parameter": r"(?i)\b(?:token|auth|api[_-]?key)=[a-zA-Z0-9_.-]{20,}\b",
    "Password Parameter": r"(?i)\bpassw(?:or)?d=[^\s&]{8,}",
    "Secret Parameter": r"(?i)\bsecret=[^\s&]{20,}",
    "Database URL": r"(?i)\bDATABASE_URL=[^\s]{20,}",
    "Potential Base64 Secret": r"(?i)(?:key|secret|token|password|credential|auth)[\s=:]+[\"']?[a-zA-Z0-9+/]{40,}={0,2}",
}

ENCODED = {
    "base64": (re.compile(r"[A-Za-z0-9+/]{20,}={0,2}"),
               lambda chunk: base64.b64decode(chunk, validate=True).decode("utf-8", errors="ignore")),
    "url": (re.compile(r"[A-Za-z0-9_.~%-]{20,}"),
            lambda chunk: urllib.parse.unquote(chunk) if "%" in chunk else ""),
}


def mask_value(value):
    return f"{value[:8]}{MASK}{value[-4:]}" if len(value) > 16 else f"{value[:4]}{MASK}"


def find_kind(text, patterns):
    return next((kind for kind, pattern in patterns.items() if re.search(pattern, text)), None)


def mask_text(text, patterns, found):
    """text 를 가려서 돌려주고, 가린 종류를 found 에 모은다."""
    for kind, pattern in patterns.items():
        def replace(match, kind=kind):
            found.append(kind)
            return mask_value(match.group(0))
        text = re.sub(pattern, replace, text)

    for pattern, decode in ENCODED.values():
        def replace_encoded(match, decode=decode):
            try:
                kind = find_kind(decode(match.group(0)), patterns)
            except ValueError:
                return match.group(0)
            if kind is None:
                return match.group(0)
            found.append(kind)
            return mask_value(match.group(0))
        text = pattern.sub(replace_encoded, text)
    return text


def mask_any(value, patterns, found):
    if isinstance(value, str):
        return mask_text(value, patterns, found)
    if isinstance(value, list):
        return [mask_any(item, patterns, found) for item in value]
    if isinstance(value, dict):
        return mask_dict(value, patterns, found)
    return value


def mask_dict(value, patterns, found):
    """키도 가린다. 가린 키가 서로 같아지면 번호를 붙여 항목을 잃지 않는다."""
    masked = {}
    for key, item in value.items():
        base = mask_text(key, patterns, found)
        name, number = base, 2
        while name in masked or (name != key and name in value):
            name, number = f"{base} ({number})", number + 1
        masked[name] = mask_any(item, patterns, found)
    return masked


def write_log(tool_name, found, session):
    """가린 종류와 개수만 남긴다. 값은 적지 않는다."""
    line = (f"{datetime.now():%Y-%m-%d %H:%M:%S} | SECRET_MASKED | tool={tool_name} | "
            f"count={len(found)} | types={','.join(sorted(set(found)))} | session={session}\n")
    try:
        with open(os.path.expanduser("~/.claude/security.log"), "a", encoding="utf-8") as log:
            log.write(line)
    except OSError as error:
        print(f"security.log 기록 실패: {error}", file=sys.stderr)


def main():
    try:
        data = json.load(sys.stdin)
    except ValueError:
        return
    remote_session = os.environ.get("OPENCLAW_SESSION_ID", "")
    patterns = {**STRICT, **LOOSE} if remote_session else STRICT
    found = []
    masked = mask_any(data.get("tool_response"), patterns, found)
    if not found:
        return
    write_log(data.get("tool_name", "unknown"), found, remote_session or data.get("session_id", "unknown"))
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PostToolUse",
        "updatedToolOutput": masked,
        "additionalContext": f"출력의 비밀값을 {MASK} 로 가렸다. 이 문자열을 파일에 옮겨 적지 않는다.",
    }}, ensure_ascii=False))


if __name__ == "__main__":
    main()
