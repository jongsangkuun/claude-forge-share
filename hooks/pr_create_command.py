"""Bash 명령에 실제로 PR 을 만드는 gh pr create 가 있는지 본다. codex-review-request.sh 가 쓴다.

사용법: python3 pr_create_command.py "<명령>"
종료 코드: 0 PR 을 만드는 gh pr create 가 있음, 1 없음(--help·--web 포함), 2 해석 못 함

따옴표 밖의 주석과 히어도큐먼트 본문은 명령이 아니므로 먼저 걷어 낸다.
남은 줄바꿈과 ; & | ( ) < > 는 명령을 나눈다.
"""
import re
import shlex
import sys

SEPARATORS = "();<>|&\n"
WORD_BREAK = " \t\n;&|()<>"
# 구분자: WORD, 'WORD', "WORD", \WORD. 인용을 풀면 모두 같은 구분자다.
HEREDOC = re.compile(r"<<(-?)[ \t]*(?:\\([A-Za-z0-9_.-]+)|(['\"])([A-Za-z0-9_.-]+)\3|([A-Za-z0-9_.-]+))")
NO_PR_OPTIONS = ("-h", "--help", "-w", "--web")
ASSIGNMENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*=")


def skip_heredoc_bodies(command, i, pending):
    """i 는 히어도큐먼트를 연 줄의 다음 줄 시작. 본문을 모두 건너뛴 위치를 돌려준다."""
    for strip_tabs, word in pending:
        while i < len(command):
            end = command.find("\n", i)
            line = command[i:] if end < 0 else command[i:end]
            i = len(command) if end < 0 else end + 1
            if (line.lstrip("\t") if strip_tabs else line) == word:
                break
    return i


def strip_comments_and_heredocs(command):
    out, pending, quote, i = [], [], None, 0
    while i < len(command):
        c = command[i]
        if quote:
            if quote == '"' and c == "\\" and i + 1 < len(command):
                out.append(command[i:i + 2])
                i += 2
                continue
            quote = None if c == quote else quote
            out.append(c)
            i += 1
        elif c == "\\" and i + 1 < len(command):
            # 줄 연속(\ + 줄바꿈)은 한 명령이다
            out.append(" " if command[i + 1] == "\n" else command[i:i + 2])
            i += 2
        elif c in "'\"":
            quote = c
            out.append(c)
            i += 1
        elif c == "#" and (i == 0 or command[i - 1] in WORD_BREAK):
            end = command.find("\n", i)
            i = len(command) if end < 0 else end
        elif command.startswith("<<<", i):
            # here-string 은 본문이 없다. 세 글자를 한 번에 넘겨야 뒤의 << 를 히어도큐먼트로 보지 않는다
            out.append(" ")
            i += 3
        elif command.startswith("<<", i):
            match = HEREDOC.match(command, i)
            if not match:
                raise ValueError("알 수 없는 히어도큐먼트 구분자")
            word = match.group(2) or match.group(4) or match.group(5)
            pending.append((match.group(1) == "-", word))
            out.append(" ")
            i = match.end()
        elif c == "\n" and pending:
            out.append("\n")
            i = skip_heredoc_bodies(command, i + 1, pending)
            pending = []
        else:
            out.append(c)
            i += 1
    if quote:
        raise ValueError("닫히지 않은 따옴표")
    return "".join(out)


def segments(command):
    lexer = shlex.shlex(strip_comments_and_heredocs(command), posix=True, punctuation_chars=SEPARATORS)
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    lexer.commenters = ""
    current = []
    for token in lexer:
        if token and all(c in SEPARATORS for c in token):
            yield current
            current = []
        else:
            current.append(token)
    yield current


def creates_pr(command):
    found = False
    for seg in segments(command):
        i = 0
        while i < len(seg) and ASSIGNMENT.match(seg[i]):
            i += 1
        if len(seg) >= i + 3 and seg[i].rsplit("/", 1)[-1] == "gh" and seg[i + 1:i + 3] == ["pr", "create"]:
            options = seg[i + 3:]
            if any(a in NO_PR_OPTIONS or a.startswith(("--help=", "--web=")) for a in options):
                return False
            found = True
    return found


def main():
    try:
        return 0 if creates_pr(sys.argv[1]) else 1
    except (ValueError, IndexError):
        return 2


if __name__ == "__main__":
    sys.exit(main())
