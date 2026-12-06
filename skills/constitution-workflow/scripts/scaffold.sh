#!/usr/bin/env bash
# scaffold.sh — constitution-workflow 스킬의 디렉토리 구조 생성기
#
# 신규(또는 기존) 프로젝트 루트에서 실행한다. 멱등(idempotent) — 이미 있는 파일/디렉토리는
# 건너뛰고 덮어쓰지 않는다. --dry-run 으로 실제 생성 없이 무엇을 만들지만 미리 볼 수 있다.
#
# 사용법:
#   scaffold.sh [--target <경로>] [--stack <스택명>|none]
#               [--project <이름>] [--package <base.package>] [--db-schema <스키마명>]
#               [--full] [--with-agents] [--dry-run]
#
#   기본(최소) : 실제로 채워 쓰는 문서만 만든다 — CLAUDE.md, .claude/constitution.md(프로젝트 설정),
#                docs/{README,WIKI_SCHEMA,log}.md, docs/task/active-task.md, docs/_lessons/, docs/database/{ddl,erd}/,
#                tools/check-all.py
#   --full     : 위에 더해 헌법 골격(docs/constants/_core·_patterns·_stack/<스택>·business-rules.md)과
#                docs/raw/ 까지 만든다(빈 템플릿 — 채울 계획이 있을 때만)
#   --stack    : 임의의 스택명(예: spring-vue, flutter, python-vue). --full 일 때 _stack/<스택>/ 골격 생성
#
# 표준 트리·각 위치의 용도는 ../references/directory-layout.md 참고.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

TARGET="$(pwd)"
STACK="none"
PROJECT_NAME="my-project"
PROJECT_DESC="{{PROJECT_DESCRIPTION}}"
PACKAGE_BASE="com.example.app"
DB_SCHEMA="app"
WITH_AGENTS=0
FULL=0
DRY_RUN=0

usage() {
  sed -n '2,22p' "$0"
  exit 1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target) TARGET="$2"; shift 2 ;;
    --stack) STACK="$2"; shift 2 ;;
    --project) PROJECT_NAME="$2"; shift 2 ;;
    --description) PROJECT_DESC="$2"; shift 2 ;;
    --package) PACKAGE_BASE="$2"; shift 2 ;;
    --db-schema) DB_SCHEMA="$2"; shift 2 ;;
    --with-agents) WITH_AGENTS=1; shift ;;
    --full) FULL=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage ;;
    *) echo "알 수 없는 인자: $1" >&2; usage ;;
  esac
done

# 스택명은 자유(소문자·숫자·하이픈). spring-vue / flutter 는 기존과 동일하게 동작한다.
if [[ ! "$STACK" =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
  echo "❌ --stack 은 소문자·숫자·하이픈만 허용합니다(예: spring-vue, python-vue, none): $STACK" >&2
  exit 1
fi

CREATED_DIRS=()
CREATED_FILES=()
SKIPPED=()

log_dry() { if [[ $DRY_RUN -eq 1 ]]; then echo "  [dry-run] $1"; fi; }

mk_dir() {
  local d="$1"
  if [[ -d "$d" ]]; then
    SKIPPED+=("$d/")
    return
  fi
  log_dry "mkdir -p $d"
  if [[ $DRY_RUN -eq 0 ]]; then mkdir -p "$d"; fi
  CREATED_DIRS+=("$d/")
}

# 파일은 이미 있으면 절대 덮어쓰지 않는다(멱등 + 기존 내용 보호).
write_file() {
  local path="$1"
  local content="$2"
  if [[ -e "$path" ]]; then
    SKIPPED+=("$path")
    return
  fi
  log_dry "write $path"
  if [[ $DRY_RUN -eq 0 ]]; then
    mkdir -p "$(dirname "$path")"
    printf '%s\n' "$content" > "$path"
  fi
  CREATED_FILES+=("$path")
}

# placeholder 치환(간단한 sed 대체 — 파일 쓰기 시점에 이미 치환된 문자열을 넘기는 방식)
subst() {
  local s="$1"
  s="${s//\{\{PROJECT_NAME\}\}/$PROJECT_NAME}"
  s="${s//\{\{PROJECT_DESCRIPTION\}\}/$PROJECT_DESC}"
  s="${s//\{\{PACKAGE_BASE\}\}/$PACKAGE_BASE}"
  s="${s//\{\{DB_SCHEMA\}\}/$DB_SCHEMA}"
  s="${s//\{\{STACK\}\}/$STACK}"
  printf '%s' "$s"
}

echo "=== constitution-workflow scaffold ==="
echo "대상: $TARGET"
echo "스택: $STACK"
echo "모드: $([[ $FULL -eq 1 ]] && echo 'full(헌법 골격 포함)' || echo '최소(빈 템플릿 생성 안 함)')"
if [[ $DRY_RUN -eq 1 ]]; then echo "(dry-run — 실제 파일을 만들지 않습니다)"; fi
echo

# ── 디렉토리 트리 ──────────────────────────────────────────────
mk_dir "$TARGET/docs"
mk_dir "$TARGET/docs/task"
mk_dir "$TARGET/docs/_lessons"
mk_dir "$TARGET/docs/database/ddl"
mk_dir "$TARGET/docs/database/erd"
mk_dir "$TARGET/tools"
if [[ $FULL -eq 1 ]]; then
  mk_dir "$TARGET/docs/constants/_core"
  mk_dir "$TARGET/docs/constants/_patterns"
  if [[ "$STACK" != "none" ]]; then
    mk_dir "$TARGET/docs/constants/_stack/$STACK"
  fi
  mk_dir "$TARGET/docs/raw/data"
fi
if [[ $WITH_AGENTS -eq 1 ]]; then
  mk_dir "$TARGET/.claude/agents"
fi

# ── 골격 파일 (템플릿에서 복사 + placeholder 치환) ──────────────
copy_template() {
  local rel="$1" dest="$2"
  local src="$SKILL_DIR/templates/$rel"
  if [[ ! -f "$src" ]]; then
    echo "  ⚠️ 템플릿 누락: $rel (건너뜀)" >&2
    return
  fi
  local content
  content="$(cat "$src")"
  write_file "$dest" "$(subst "$content")"
}

copy_template "CLAUDE.md" "$TARGET/CLAUDE.md"
copy_template "project-constitution.md" "$TARGET/.claude/constitution.md"   # 프로젝트 설정(SKILL.md §0)
copy_template "WIKI_SCHEMA.md" "$TARGET/docs/WIKI_SCHEMA.md"
copy_template "active-task-template.md" "$TARGET/docs/task/active-task.md"
if [[ $FULL -eq 1 ]]; then
  copy_template "business-rules.md" "$TARGET/docs/constants/business-rules.md"
fi

write_file "$TARGET/docs/log.md" "# 변경 이력

(시계열 — 아래로 append. WIKI_SCHEMA.md §운영 프로세스 참고)
"

write_file "$TARGET/docs/README.md" "# $(subst '{{PROJECT_NAME}}') Wiki

이 디렉터리는 문서 위키입니다. 구조·규칙은 [WIKI_SCHEMA.md](./WIKI_SCHEMA.md) 참고.

## 디렉터리 지도

- \`task/active-task.md\` — 현재 작업 포인터 · \`log.md\` — 변경 이력
- \`_lessons/\` — 교훈 색인
- \`database/\` — DDL/ERD
- 프로젝트 설정(스킬 기본값 덮어쓰기): \`../.claude/constitution.md\`
"

write_file "$TARGET/docs/_lessons/README.md" "# 교훈 색인

새 lesson 추가 시 이 파일에 날짜별 섹션 아래 한 줄(링크 + 요약)을 등재한다.
형식은 스킬의 \`templates/lesson-template.md\` 참고.
"

write_file "$TARGET/tools/README.md" "# tools/ — 정합성 검사 도구

🔴 이 문서에 도구 개수·이름을 적지 않는다 — 정본은 실행 배너다.

\`\`\`bash
python3 tools/check-all.py   # 첫 줄 배너가 도구 목록을 알려준다
\`\`\`

새 \`check-*.py\` 를 추가하면 등록 없이 \`check-all.py\` 에 자동 편입된다.
새 도구를 만들지 판단하는 기준은 스킬의 \`references/constitution-tree.md\` §5 참고.
"

if [[ ! -f "$TARGET/tools/check-all.py" ]]; then
  CHECK_ALL_SRC="$SKILL_DIR/scripts/check-all.py.skeleton"
  if [[ -f "$CHECK_ALL_SRC" ]]; then
    write_file "$TARGET/tools/check-all.py" "$(cat "$CHECK_ALL_SRC")"
    [[ $DRY_RUN -eq 0 && -f "$TARGET/tools/check-all.py" ]] && chmod +x "$TARGET/tools/check-all.py" 2>/dev/null || true
  fi
fi

# _core 골격(빈 헤더만 — --full 일 때만. 실제 규칙 본문은 스킬 references/ 를 프로젝트가 직접 옮겨 채운다)
if [[ $FULL -eq 1 ]]; then
for f in pdca-workflow multi-agent codex-review git-strategy qa-test-data-hygiene; do
  write_file "$TARGET/docs/constants/_core/$f.md" "# ${f//-/ }

> T1 자산 — 이 프로젝트를 만든 constitution-workflow 스킬의 \`references/\` 를 참고해 채울 것.
> 스킬 원본과 이 프로젝트의 실제 운영 방식이 달라지면, 실제 운영 방식을 채택하고
> \"⚠️ 정정(날짜)\"로 경위를 남긴다.
"
done
fi

if [[ $FULL -eq 1 && "$STACK" != "none" ]]; then
  for f in api-constitution fo-constants db-constitution secure-coding; do
    write_file "$TARGET/docs/constants/_stack/$STACK/$f.md" "# $STACK — ${f//-/ }

> T2 골격 — placeholder(\`{{PACKAGE_BASE}}\`=\`$PACKAGE_BASE\`, \`{{DB_SCHEMA}}\`=\`$DB_SCHEMA\`)
> 를 실제 값으로 채운 뒤 내용을 작성할 것.
"
  done
fi

if [[ $WITH_AGENTS -eq 1 ]]; then
  for role in orchestrator db api fe qa doc review; do
    # bash 3.2(macOS 기본)는 ${var^} 대소문자 치환을 지원하지 않으므로 tr 로 대체
    role_cap="$(printf '%s' "${role:0:1}" | tr '[:lower:]' '[:upper:]')${role:1}"
    write_file "$TARGET/.claude/agents/$role-agent.md" "---
description: {{$role 담당 한 줄 설명}}
model: sonnet
tools: All tools
---

# $role_cap Agent

## 역할
{{역할 정의}}

## 담당 영역
- {{경로}}

## 침범 금지
- {{다른 담당 영역}}

## 보고 규칙
- 완료: report \"[$role_cap 완료] ...\"
- 실패: report \"[$role_cap 실패] ...\"
"
  done
fi

# ── 오케스트레이션 인프라는 만들지 않는다 ──────────────────────
echo
echo "ℹ️  멀티 에이전트 운영 방식은 .claude/constitution.md 의 '에이전트 운영 방식'에서 고른다."
echo "    모드 B(Claude Code 서브에이전트)는 --with-agents 로 .claude/agents/ 골격을 만든다."
echo "    모드 A(상주 워커 세션)의 분배·보고 장치는 이 스크립트가 만들지 않는다 — 설계가 끝난 뒤"
echo "    영역이 둘 이상이거나 며칠짜리 작업이면 하네스 반영(apply-harness 스킬, /radcns-constitution-workflow:harness)을 요청할 수 있다."
echo "    참고: $SKILL_DIR/references/orchestration.md"
echo

# ── 요약 ────────────────────────────────────────────────────
echo "=== 요약 ==="
echo "생성된 디렉토리: ${#CREATED_DIRS[@]}개"
echo "생성된 파일: ${#CREATED_FILES[@]}개"
echo "건너뜀(이미 존재): ${#SKIPPED[@]}개"
if [[ $DRY_RUN -eq 1 ]]; then
  echo
  echo "(dry-run 이었습니다 — 실제로 생성하려면 --dry-run 을 빼고 다시 실행하세요)"
fi
