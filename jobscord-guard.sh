#!/bin/bash
# JOBSCORD 안전 훅 (이승한 개인용)
# Claude Code가 Bash 명령을 실행하기 바로 전에 검사한다.
# 위험한 명령이면 exit 2 -> 명령이 실행되지 않고, 아래 메시지가 Claude에게 간다.

cmd=$(/usr/bin/python3 -c 'import json, sys; print(json.load(sys.stdin).get("tool_input", {}).get("command", ""))' 2>/dev/null)
if [ $? -ne 0 ]; then
  echo "JOBSCORD 안전 훅: 명령을 읽지 못해서 막았어요. 우회하지 말고 사용자에게 알리세요." >&2
  exit 2
fi

block() {
  echo "JOBSCORD 안전 훅: [$1] 명령은 에이전트가 실행할 수 없어요. 다른 방법으로 우회하지 말고, 사용자가 직접 칠 명령을 보여 주세요." >&2
  exit 2
}

has() {
  printf '%s\n' "$cmd" | grep -Eq -- "$1"
}

# git 다음에 옵션(-C . 같은 것)이 붙어도 하위 명령을 찾도록 하는 앞부분
G='git([[:space:]]+-[^[:space:]]*([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+'

# 1) push는 전부 사용자가 직접 한다
has "${G}push([[:space:]]|$)" && block "git push"

# 2) 기록이나 작업을 지우는 git 명령
has "${G}reset[^;&|]*--hard" && block "git reset --hard"
has "${G}clean([[:space:]]|$)" && block "git clean"
has "${G}rebase([[:space:]]|$)" && block "git rebase"
has "${G}pull[^;&|]*--rebase" && block "git pull --rebase"
has "${G}branch[^;&|]*[[:space:]](-[A-Za-z]*D|--force|-f)([[:space:]]|$)" && block "git branch 강제 삭제/이동"
has "${G}stash[[:space:]]+(clear|drop)" && block "git stash clear/drop"
has "${G}(checkout|restore)[^;&|]*[[:space:]]\.([[:space:]]|$)" && block "모든 수정 취소"
has "${G}[a-z-]+[^;&|]*[[:space:]](--force|-f)([[:space:]=]|$)" && block "git 강제 옵션"
has "${G}(filter-branch|filter-repo|update-ref|replace|gc)([[:space:]]|$)" && block "기록 바꾸기"
has "${G}reflog[[:space:]]+(expire|delete)" && block "reflog 지우기"
has "${G}config[^;&|]*--global" && block "git config --global"
has "${G}remote[[:space:]]+(set-url|remove|rm|rename|add)" && block "git remote 바꾸기"

# 3) 비밀값
if has '(^|[^A-Za-z0-9_])\.env([^A-Za-z0-9_]|$)'; then
  has '^[[:space:]]*git[[:space:]]+check-ignore' || block ".env 접근"
fi
has 'user-secrets' && block "dotnet user-secrets"

# 4) 컴퓨터 전체에 영향을 주는 명령
has '(^|[;&|[:space:]])sudo[[:space:]]' && block "sudo"
has '(^|[;&|[:space:]])rm[[:space:]]+-[A-Za-z]*[rRf]' && block "rm -r / rm -f"
has 'docker.*(down[^;&|]*(-v|--volumes)|volume[[:space:]]+(rm|prune)|system[[:space:]]+prune)' && block "DB 데이터 삭제"
has '(^|[;&|[:space:]])gh[[:space:]]' && block "gh"

exit 0
