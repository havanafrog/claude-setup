---
name: worklog
description: 현재 Claude Code 대화 세션을 Notion 데이터베이스에 세션 단위로 기록한다. 세션 1개 = 행(페이지) 1개, 제목은 "YYYY-MM-DD · 세션이름". 사용자가 "/worklog" 라고 입력할 때만 실행(자동 호출 금지). 세션 전환·컨텍스트 compact 전에 질문/내용/+α를 Notion에 남기는 용도.
disable-model-invocation: true
---

# Worklog → Notion (세션별 페이지 기록)

현재 대화 세션을 Notion **작업로그 DB의 행 하나**로 남긴다. **행 제목 = 세션 이름**
(`/rename` 으로 준 이름), 세션 안에서 한 개별 작업들은 그 페이지 하위 **인라인 DB**의
행으로 쌓는다. 대화형 세션에서 **살아있는 Notion MCP**(`mcp__notion__*`)를 직접
사용한다(백그라운드 훅 아님). 세션 끝 / compact 직전에 `/worklog` 한 번 호출하면 된다.

```
DB: Claude Code 작업로그
└ 행/페이지: 2026-08-14 · [Notion_연동]     ← 세션 하나
   ├ ## 개요
   ├ 인라인 DB: 저장 포인트                  ← 개별 작업 = SP 행
   │   ├ SP1 · Notion MCP 로컬 연동 스킬 작성
   │   └ SP2 · worklog 세션명 페이지화
   └ ## +α (결정·결과·후속)
```

## 대상 DB (고정)
- **Claude Code 작업로그** — `data_source_id: <YOUR_DATA_SOURCE_ID>`
- 위치: "💾 공부" 페이지 하위 (`<YOUR_PARENT_PAGE_ID>`)
- 컬럼(스키마): `과제`(title) · `날짜`(date, 키는 `date:날짜:start`) · `주제`(multi_select: `MLOps` `보안` `정리` `Notion연동` `배포` `버그수정`) · `상태`(select: `완료` `진행` `보류`)
- **`과제` 컬럼에는 이제 세션 제목이 들어간다** — 개별 과제는 저장 포인트 DB로 내려갔다.
  컬럼 이름만 옛것(기존 행 호환). `세션`으로 바꿔도 무해하며, 그 경우 이 문서의 `과제`를 그렇게 읽으면 된다.

## 절차

1. **연결 확인** — `mcp__notion__notion-get-users`(`user_id:"self"`)로 워크스페이스 확인.
   `not connected`면 중단하고 아래 *연결이 없을 때*를 안내한다. 붙어 있으면 어떤
   계정/워크스페이스인지 한 줄로 알린다(엉뚱한 곳 방지 — <YOUR_NOTION_ACCOUNT> 이어야 정상).

2. **세션 이름·날짜 확보** — 손으로 추측하지 말고 헬퍼를 쓴다. 현재 세션의 프로젝트
   폴더를 `--cwd`로 넘긴다(환경에 있는 작업 디렉터리 그대로):

   ```powershell
   & "<PYTHON>" "<WORKLOG_DIR>\session_name.py" --cwd "<프로젝트 폴더>"
   ```

   → `{"name":..., "date":..., "title":"YYYY-MM-DD · 이름", "transcript_path":...}`

   - `title`을 그대로 `과제`(제목)에, `date`를 `날짜`에 쓴다. `date`는 **세션이 시작된 날**
     이지 오늘이 아니다 — 날을 넘긴 세션도 시작일로 묶인다.
   - `/rename` 을 안 한 세션은 이름이 자동 slug(`velvety-crafting-wozniak` 같은 것)로
     나온다. 그대로 써도 되지만, 사용자에게 "`/rename <이름>` 하면 다음부터 알아보기
     쉽다"고 **한 줄만** 덧붙인다.
   - 에러가 나면 사용자에게 원하는 세션 이름을 묻고 진행한다. 여기서 멈추지 말 것.

3. **기존 행 확인 (중복 방지)** — 같은 `title`의 행이 이미 있는지 `notion-search` 또는
   작업로그 DB 조회로 확인한다. 있으면 **새 행을 만들지 않고** 그 페이지의 기존
   `저장 포인트` DB `data_source_id`를 `fetch`로 찾아 **SP 행만 추가**하고, 본문 `## 개요`
   / `## +α`는 새 내용을 반영해 갱신한다. 한 세션에서 `/worklog`를 두 번 불러도 행이
   두 개 생기면 안 된다.

4. **세션 행 생성** — `mcp__notion__notion-create-pages`로
   `parent: {type:"data_source_id", data_source_id:"<YOUR_DATA_SOURCE_ID>"}`
   아래에 행 하나:
   - `과제`: 2번의 `title`
   - `날짜`: 2번의 `date`
   - `주제`: 세션에서 다룬 것 전부(배열). 없으면 가장 가까운 것.
   - `상태`: 세션 전체 기준 완료 / 진행 / 보류
   - 이모지 아이콘 붙이면 보기 좋다.

   **이게 5번보다 먼저다** — 세션 페이지가 있어야 그 하위에 인라인 DB를 만들 수 있다.

5. **저장 포인트 DB 생성** (3번에서 기존 행을 찾았으면 건너뛴다) — 세션 페이지를 부모로
   `notion-create-database`:
   ```
   parent: {page_id: <세션 페이지 id>}, title: "저장 포인트"
   schema: CREATE TABLE ("SP" TITLE, "질문" RICH_TEXT, "내용" RICH_TEXT,
           "분류" SELECT('조사':blue, '버그수정':orange, '검증':green, '설정':gray, '정리':default))
   ```

6. **SP 행 추가** — 세션을 **독립된 작업 단위로** 나눠, 반환된 `data_source_id`에
   `notion-create-pages`로 작업당 한 행(한 번 호출에 배열로 가능):
   - `SP`(제목): `SP1 · <요지>`
   - `질문`: 사용자가 물어본 것 / `내용`: 한 것·답·결과를 **한두 줄 요지로** / `분류`: 위 옵션 중 하나
   - 긴 설명·코드·표·callout은 그 **행 페이지의 `content`** 에 넣는다(테이블 셀엔 리치텍스트만 가능).

7. **세션 페이지 본문** — `notion-update-page`(`replace_content`)로 아래처럼.
   `<database>` 태그를 원하는 위치에 두면 DB 블록이 그 자리로 온다. **태그를 빼면 DB가
   지워지니 반드시 포함할 것**:
   ```
   ## 개요
   <이 세션에서 뭘 했는지 한두 줄>

   <database url="<생성된 DB url>" inline="true">저장 포인트</database>

   ## +α (결정·결과·후속)
   <결론, 남은 과제>
   ```

8. **민감정보 제외 (필수)** — 비밀번호·API 키·토큰·자격증명·내부 IP는 **본문에 절대 넣지
   않는다**. 사실만 기술하고 값은 생략("DB 비번을 env로 이관"은 O, 실제 값은 X).

9. **결과 보고** — 생성/갱신한 세션 행 제목 + SP 개수 + DB URL을 알린다.

## 큐 flush (SessionEnd 훅과 연동)

자동 훅이 종료된 세션들을 `<WORKLOG_DIR>\queue.jsonl` 에 쌓아둔다(한 줄 = 한 세션).
SessionStart 훅이 큐가 비어있지 않으면 이 처리를 요청한다. flush 절차:

1. 이름·날짜·transcript 경로를 한 번에 뽑는다:
   ```powershell
   & "<PYTHON>" "<WORKLOG_DIR>\session_name.py" --queue
   ```
2. `error`가 있는 항목(transcript가 이미 삭제된 오래된 세션)은 **올릴 게 없으니 큐에서만
   제거**한다. 재시도해도 되살아나지 않는다.
3. 나머지는 각 `transcript_path`(JSONL)를 읽어(사용자 프롬프트 + assistant 응답 위주)
   위 절차 3~7대로 세션당 행 하나씩 만든다. `title`/`date`는 헬퍼가 준 값을 쓴다 —
   오늘 날짜로 덮어쓰지 말 것.
4. 성공적으로 올린 항목은 큐에서 제거(파일 재작성). 사소한/빈 세션은 건너뛰되 큐에선 제거.
5. 사용자가 원치 않으면 건너뛰고 큐는 그대로 둔다.

`/worklog` 수동 호출 시에도, 큐에 밀린 게 있으면 현재 세션과 함께 flush한다.

## 연결이 없을 때

이 스킬은 **호스팅 Notion MCP**(`https://mcp.notion.com/mcp`, OAuth)를 쓴다 — 로컬
토큰 방식(`notion-local` 스킬)의 `API-*` 툴이 아니라 `notion-*` 툴이다. 둘을 섞지 말 것.

그 서버가 특정 프로젝트 하나에만 local scope로 등록돼 있으면 **다른 폴더에서는
`/worklog`가 1번에서 죽는다.** 모든 프로젝트에서 쓰려면 user scope로 올린다:

```powershell
claude mcp add --transport http --scope user notion https://mcp.notion.com/mcp
```

추가 후 `/mcp`에서 OAuth 인증을 한 번 해주고, `claude mcp list`로 `✔ Connected` 확인.

## 참고
- 완전 자동(SessionEnd 훅)은 async 작업 완료 전 종료 문제([claude-code#41577]) + 훅/헤드리스에선 이 대화형 Notion MCP가 안 붙는 제약 때문에 비권장. 그래서 **사용자 호출형 `/worklog`** 가 기본.
- DB가 삭제/이동돼 `data_source_id`가 안 맞으면, `notion-search`로 "Claude Code 작업로그"를 찾아 새 id를 쓰거나 없으면 `notion-create-database`로 재생성(스키마 위와 동일) 후 기록한다.
- 세션 이름은 transcript의 `{"type":"custom-title"}` 줄에서 온다. `session_name.py`는
  `custom-title` → 자동 `slug` → 첫 프롬프트 순으로 떨어진다. `os.getcwd()`나
  `sessions\*.json`의 `status`로는 현재 세션을 식별할 수 없어서(각각 System32로 뜨는 문제,
  `busy`가 여러 개 뜨는 문제) `--cwd` 매칭을 쓴다.
