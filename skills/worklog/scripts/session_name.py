"""세션 이름 + 세션 날짜를 뽑는다. worklog 스킬용.

이름 우선순위: /rename 으로 준 이름 → Claude Code 자동 slug → 첫 사용자 프롬프트 앞부분.
날짜는 transcript 첫 엔트리의 timestamp 를 로컬 날짜로 변환한 것 — "오늘"이 아니라 그 세션이 돌던 날.

usage:
  python session_name.py --cwd "<프로젝트 폴더>"   # 지금 돌고 있는 세션 (이게 기본 용법)
  python session_name.py <transcript.jsonl>        # 지난 세션 하나
  python session_name.py --queue                   # queue.jsonl 에 밀린 세션 전부
출력: 한 줄 = JSON {name, date, title, transcript_path}

os.getcwd() 로는 현재 세션을 찾을 수 없다 — 훅/툴이 python 을 엉뚱한 cwd(System32 등)에서
띄운다. sessions\\*.json 의 status 도 못 쓴다('busy' 가 여러 개 뜬다). 그래서 --cwd 를 받는다.
"""
import sys, os, io, json, re, glob
from datetime import datetime

HERE = os.path.dirname(os.path.abspath(__file__))
QUEUE = os.path.join(HERE, "queue.jsonl")
CLAUDE = os.path.join(os.path.expanduser("~"), ".claude")

# Windows 기본 로케일(cp949)로는 한글 세션명을 못 찍는다.
sys.stdout.reconfigure(encoding="utf-8")


def resolve(path, name_hint=None):
    """transcript 한 개 → {name, date, title, transcript_path}."""
    custom, slug, first_prompt, started = None, None, None, None
    try:
        with io.open(path, encoding="utf-8") as f:
            for line in f:
                if not line.strip():
                    continue
                try:
                    d = json.loads(line)
                except ValueError:
                    continue  # 반쯤 쓰인 줄 — 버리고 계속
                # 마지막 rename 이 이긴다. /rename 을 여러 번 했을 수 있다.
                if d.get("type") == "custom-title" and d.get("customTitle"):
                    custom = d["customTitle"]
                if d.get("slug") and not slug:
                    slug = d["slug"]
                if started is None and d.get("timestamp"):
                    started = d["timestamp"]
                if first_prompt is None and d.get("type") == "user" and not d.get("isMeta"):
                    c = (d.get("message") or {}).get("content")
                    if isinstance(c, str) and c.strip() and not c.lstrip().startswith("<"):
                        first_prompt = " ".join(c.split())[:40]
    except OSError as e:
        return {"error": f"{type(e).__name__}: {e}", "transcript_path": path}

    name = (custom or name_hint or slug or first_prompt
            or os.path.splitext(os.path.basename(path))[0])
    date = ""
    if started:
        try:
            date = (datetime.fromisoformat(started.replace("Z", "+00:00"))
                    .astimezone().strftime("%Y-%m-%d"))
        except ValueError:
            pass
    return {
        "name": name,
        "date": date,
        "title": f"{date} · {name}" if date else name,
        "transcript_path": path,
    }


def live_session(cwd):
    """--cwd 로 준 폴더에서 돌고 있는 세션 → (transcript_path, sessions.json 의 name).

    같은 폴더에 세션이 여러 개면 가장 최근에 갱신된 것을 고른다.
    """
    want = os.path.normcase(os.path.abspath(cwd))
    best = None
    for f in glob.glob(os.path.join(CLAUDE, "sessions", "*.json")):
        try:
            d = json.load(io.open(f, encoding="utf-8"))
        except Exception:
            continue  # 세션이 지금 쓰고 있는 중일 수 있다
        if not d.get("cwd") or not d.get("sessionId"):
            continue
        if os.path.normcase(os.path.abspath(d["cwd"])) != want:
            continue
        if best is None or d.get("updatedAt", 0) > best.get("updatedAt", 0):
            best = d
    if best is None:
        return None, None
    mangled = re.sub(r"[^A-Za-z0-9]", "-", best["cwd"])
    tp = os.path.join(CLAUDE, "projects", mangled, best["sessionId"] + ".jsonl")
    return tp, best.get("name")


args = sys.argv[1:]

if args[:1] == ["--queue"]:
    if not os.path.exists(QUEUE):
        sys.exit(0)
    with io.open(QUEUE, encoding="utf-8") as f:
        for line in f:
            if not line.strip():
                continue
            entry = json.loads(line)
            tp = entry.get("transcript_path")
            out = resolve(tp) if tp else {"error": "transcript_path 없음"}
            out["session_id"] = entry.get("session_id")
            print(json.dumps(out, ensure_ascii=False))

elif args[:1] == ["--cwd"]:
    if len(args) < 2:
        print(json.dumps({"error": "--cwd 뒤에 폴더 경로가 필요하다"}, ensure_ascii=False))
        sys.exit(2)
    tp, hint = live_session(args[1])
    if not tp:
        print(json.dumps({"error": f"그 폴더의 세션을 못 찾았다: {args[1]}"}, ensure_ascii=False))
        sys.exit(1)
    print(json.dumps(resolve(tp, hint), ensure_ascii=False))

elif args:
    print(json.dumps(resolve(args[0]), ensure_ascii=False))

else:
    print(__doc__)
    sys.exit(2)
