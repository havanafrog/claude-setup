"""SessionEnd 훅 — 종료된 세션의 transcript 경로를 큐에 append (즉시 끝남, Notion/네트워크 없음).
stdin으로 Claude Code가 주는 JSON(transcript_path, session_id, cwd, reason)을 받는다."""
import sys, json, os
from datetime import datetime

# 경로는 이 스크립트 위치에서 유도한다 — 폴더를 옮겨도 안 깨진다.
HERE = os.path.dirname(os.path.abspath(__file__))
QUEUE = os.path.join(HERE, "queue.jsonl")
DEBUG = os.path.join(HERE, "hook_debug.log")


def dbg(msg):
    """훅이 발화했다는 사실 자체를 남긴다. 절대 예외를 밖으로 내보내지 않는다."""
    try:
        os.makedirs(os.path.dirname(DEBUG), exist_ok=True)
        with open(DEBUG, "a", encoding="utf-8") as f:
            f.write(f"{datetime.now().isoformat(timespec='seconds')} {msg}\n")
    except Exception:
        pass


# 파싱보다 먼저 — 여기까지 왔으면 훅은 확실히 발화했다.
dbg("INVOKED")

raw = b""
try:
    # stdin은 항상 UTF-8. Windows 기본 로케일(cp949)로 읽으면 경로의 한글이 깨진다.
    raw = sys.stdin.buffer.read()
    data = json.loads(raw.decode("utf-8"))
    dbg(f"PARSED bytes={len(raw)} keys={sorted(data.keys())}")
except Exception as e:
    data = {}
    dbg(f"PARSE_FAIL bytes={len(raw)} err={type(e).__name__}: {e} raw={raw[:300]!r}")

tp = data.get("transcript_path")
dbg(f"transcript_path={'있음' if tp else '없음'} reason={data.get('reason')!r}")
if tp:
    entry = {
        "transcript_path": tp,
        "cwd": data.get("cwd"),
        "session_id": data.get("session_id"),
        "reason": data.get("reason"),
        "ended_at": datetime.now().isoformat(timespec="seconds"),
    }
    try:
        os.makedirs(os.path.dirname(QUEUE), exist_ok=True)
        with open(QUEUE, "a", encoding="utf-8") as f:
            f.write(json.dumps(entry, ensure_ascii=False) + "\n")
        dbg("QUEUED ok")
    except Exception as e:
        # 쓰기 실패로 세션 종료를 막지 않는다. 사실만 남기고 조용히 끝낸다.
        dbg(f"QUEUE_WRITE_FAIL {type(e).__name__}: {e}")
else:
    dbg("SKIPPED (transcript_path 없음)")

sys.exit(0)  # 항상 빠르게 성공 종료 (세션 종료를 막지 않음)
