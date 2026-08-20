"""SessionStart 훅 — 큐에 밀린 세션 로그가 있으면 Claude에게 '정리해서 Notion에 올려라' 컨텍스트를 주입."""
import sys, json, os
from datetime import datetime

# 경로는 이 스크립트 위치에서 유도한다 — 폴더를 옮겨도 안 깨진다.
HERE = os.path.dirname(os.path.abspath(__file__))
QUEUE = os.path.join(HERE, "queue.jsonl")
DEBUG = os.path.join(HERE, "hook_debug.log")

try:
    os.makedirs(os.path.dirname(DEBUG), exist_ok=True)
    with open(DEBUG, "a", encoding="utf-8") as f:
        f.write(f"{datetime.now().isoformat(timespec='seconds')} NUDGE INVOKED\n")
except Exception:
    pass

n = 0
if os.path.exists(QUEUE):
    with open(QUEUE, encoding="utf-8") as f:
        n = sum(1 for line in f if line.strip())

if n:
    # 스펙은 스킬에만 둔다 — 여기 복사하면 둘이 어긋난다.
    ctx = (
        f"[worklog] Notion 기록 대기 중인 지난 세션 {n}건이 있습니다({QUEUE}). "
        f"worklog 스킬의 '큐 flush' 절차대로 처리하세요 — 세션 1건 = 작업로그 DB 행 1개, "
        f"제목은 session_name.py --queue 가 주는 title 그대로. "
        f"사용자가 원치 않으면 건너뛰세요."
    )
    print(json.dumps({
        "hookSpecificOutput": {
            "hookEventName": "SessionStart",
            "additionalContext": ctx,
        }
    }))

sys.exit(0)
