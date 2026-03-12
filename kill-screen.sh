#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: kill-screen.sh <session_name_or_pid>

指定した screen セッションとその全子プロセスを強制終了します。

引数:
  session_name_or_pid   screen セッション名または PID

例:
  kill-screen.sh my_session
  kill-screen.sh 12345
EOF
  exit 1
}

[[ $# -lt 1 ]] && usage

TARGET="$1"

# screen セッションの PID を取得
SESSION_PID=$(screen -ls 2>/dev/null | grep -E "[0-9]+\\.${TARGET}" | awk '{print $1}' | cut -d. -f1 || true)

if [[ -z "$SESSION_PID" ]]; then
  echo "エラー: screen セッション '${TARGET}' が見つかりません" >&2
  echo ""
  echo "利用可能なセッション:"
  screen -ls || true
  exit 1
fi

# 複数マッチした場合
MATCH_COUNT=$(echo "$SESSION_PID" | wc -l | tr -d ' ')
if [[ "$MATCH_COUNT" -gt 1 ]]; then
  echo "エラー: '${TARGET}' に複数のセッションがマッチしました:" >&2
  screen -ls | grep -E "[0-9]+\\.${TARGET}"
  echo ""
  echo "PID を直接指定してください"
  exit 1
fi

echo "対象セッション: ${SESSION_PID}.${TARGET}"

# 子プロセスを再帰的に取得して kill
kill_tree() {
  local pid=$1
  local children
  children=$(pgrep -P "$pid" 2>/dev/null || true)
  for child in $children; do
    kill_tree "$child"
  done
  if kill -0 "$pid" 2>/dev/null; then
    echo "  kill -9 $pid ($(ps -p "$pid" -o comm= 2>/dev/null || echo "unknown"))"
    kill -9 "$pid" 2>/dev/null || true
  fi
}

echo "子プロセスを含めて強制終了します"
kill_tree "$SESSION_PID"

# screen セッション自体も念のため quit
screen -S "$SESSION_PID" -X quit 2>/dev/null || true

echo "完了"
