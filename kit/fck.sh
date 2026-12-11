#!/usr/bin/env bash
# FCK USAGE LIMITS: keeps your agent working on a model on your own computer. macOS, Linux, Windows (Git Bash).
#   bash .fck/fck.sh            Claude Code on your local model, picks up HANDOFF.md and keeps going
#   bash .fck/fck.sh codex      Codex on your local model (its --oss mode)
#   bash .fck/fck.sh opencode   OpenCode on your local model
#   bash .fck/fck.sh mix        Claude Code on your local model next to your cloud agent, does the [local] steps
#   bash .fck/fck.sh check      Is Ollama running, is the model pulled, does it fit your GPU
#   bash .fck/fck.sh hook       Claude Code runs this by itself when a turn ends on a usage limit
# The model is the LOCAL line of HANDOFF.md (or FCK_MODEL). Nothing here spends cloud tokens.

ROOT=$(cd "$(dirname "$0")/.." && pwd)
H="$ROOT/HANDOFF.md"
MODE=${1:-claude}
M=$(sed -n -E 's/^LOCAL:[[:space:]]*//p' "$H" 2>/dev/null | head -n 1 | tr -d '\r' | sed -E 's/[[:space:]]+$//')
M=${FCK_MODEL:-${M:-qwen3.5:9b}}
WIN=; case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) WIN=1 ;; esac

GO="Pick it up. Read HANDOFF.md, then run git status and git diff. Finish the NOW step first (the files may be ahead of the handoff), then do the NEXT steps in order. After every finished step rewrite HANDOFF.md in its own format, one line per key: move the step to DONE with its proof, set NOW and NEXT, and set LAST to you, $M and the time. When NEXT is empty, stop and tell me what you did. Never commit or push."
GO_MIX="Pick it up local. A cloud agent is working next to you. Read HANDOFF.md. Do only the NEXT steps tagged [local], one at a time, and never edit a file the NOW step is working on. After each one, move it to DONE in HANDOFF.md with its proof. Stop when no [local] step is left. Never commit or push."

need() { command -v "$1" >/dev/null 2>&1 || { echo "FCK: $1 is not installed. $2"; exit 1; }; }

case "$MODE" in
  claude|mix)
    need ollama "Get it at https://ollama.com/download"
    need claude "Get Claude Code at https://code.claude.com"
    cd "$ROOT" || exit 1
    go=$GO; [ "$MODE" = mix ] && go=$GO_MIX
    # a light Claude Code for a 64k local model: core tools only, no MCP servers, no skills or slash commands
    tools="Bash,Read,Edit,Write,Glob,Grep"; [ -n "$WIN" ] && tools="Bash,PowerShell,Read,Edit,Write,Glob,Grep"
    set -- --tools "$tools" --strict-mcp-config --disable-slash-commands
    [ -f .fck/guard.json ] && set -- "$@" --settings .fck/guard.json      # the guard: no commit, push, git config or rm -rf
    export FCK_LOCAL=1
    ollama launch claude --model "$M" --yes -- "$@" "$go"; rc=$?
    if [ "$rc" -ne 0 ]; then
      echo "FCK: the local window stopped (code $rc). Check the model: bash .fck/fck.sh check"
      [ -t 0 ] && read -r -p "Press Enter to close " _
    fi
    exit "$rc" ;;
  codex)
    need ollama "Get it at https://ollama.com/download"
    need codex "Get Codex CLI at https://developers.openai.com/codex"
    cd "$ROOT" || exit 1
    export FCK_LOCAL=1
    exec codex --oss --local-provider ollama -m "$M" -c model_context_window=65536 "$GO" ;;
  opencode)
    need ollama "Get it at https://ollama.com/download"
    cd "$ROOT" || exit 1
    export FCK_LOCAL=1
    echo "FCK: opening OpenCode on $M. Say: pick it up"
    exec ollama launch opencode --model "$M" ;;
  check)
    echo "local model: $M"
    if ! command -v ollama >/dev/null 2>&1; then echo "Ollama is not installed: https://ollama.com/download"; exit 0; fi
    if ! have=$(ollama list 2>/dev/null); then echo "Ollama is installed but not running. Open the Ollama app (or run: ollama serve) and try again"; exit 0; fi
    w=$(printf '%s' "$M" | tr 'A-Z' 'a-z'); case "$w" in *:*) ;; *) w="$w:latest" ;; esac
    if ! printf '%s\n' "$have" | awk 'NR > 1 { print tolower($1) }' | grep -qx "$w"; then echo "not pulled yet. Run: ollama pull $M"; exit 0; fi
    echo "pulled. Loading it to see where it runs..."
    ollama run "$M" "say ok" </dev/null >/dev/null 2>&1
    p=$(ollama ps 2>/dev/null | awk -v w="$w" 'tolower($1) == w { for (i = 2; i <= NF; i++) if ($i ~ /^(GPU|CPU|CPU\/GPU)$/) { s = $(i-1) " " $i; c = $(i+1) } } END { print s "|" c }')
    on=${p%%|*}; ctx=${p##*|}
    echo "runs on: ${on:-unknown}   context: ${ctx:-unknown}"
    case "$ctx" in
      ''|*[!0-9]*) ;;
      *) if [ "$ctx" -lt 65536 ]; then echo "context is $ctx. Set Ollama's context to 64k (README, Set it up), restart Ollama and run this again"; exit 0; fi ;;
    esac
    case "$on" in
      "100% GPU") echo "ready: it fits your GPU with a 64k context" ;;
      "100% CPU") echo "it runs on the CPU only, so it is slow. A GPU or an Apple chip makes it fast" ;;
      *CPU/GPU) echo "part of it runs on the CPU, so it is slower. For speed put a smaller model on the LOCAL line of HANDOFF.md" ;;
    esac
    exit 0 ;;
  hook) ;;
  *) echo "usage: bash .fck/fck.sh [claude|codex|opencode|mix|check]"; exit 1 ;;
esac

# ---- hook: Claude Code just hit its usage limit ----
cat >/dev/null
[ -n "${FCK_LOCAL:-}" ] && exit 0                                                       # already on the local model
case "${ANTHROPIC_BASE_URL:-}" in *localhost*|*127.0.0.1*) exit 0 ;; esac
[ -f "$H" ] || exit 0
now=$(date +%s); last=; [ -f "$ROOT/.fck/.fired" ] && last=$(tr -dc '0-9' < "$ROOT/.fck/.fired")
[ -n "$last" ] && [ $(( now - last )) -lt 600 ] && exit 0                               # one window per limit, not one per retry
printf '%s\n' "$now" > "$ROOT/.fck/.fired"

# stamp the LAST line of the handoff (add it if it's missing)
L="LAST: Claude Code hit its usage limit at $(date '+%Y-%m-%d %H:%M'). Switched to $M on this computer." \
  awk 'BEGIN { l = ENVIRON["L"] } /^LAST:/ && !d { print l; d = 1; next } { print } END { if (!d) print l }' "$H" > "$H.fck-tmp" && mv "$H.fck-tmp" "$H"

# open a new window: the same Claude Code, now on the local model, picking it up
open_window() {
  if [ -n "${FCK_DRY:-}" ]; then echo "would open: Claude Code on $M in $ROOT"; return 0; fi
  if [ -n "$WIN" ]; then
    w=$(cygpath -w "$ROOT"); w=${w//\'/\'\'}
    powershell.exe -NoProfile -Command "Start-Process powershell -WorkingDirectory '$w' -ArgumentList '-NoExit -ExecutionPolicy Bypass -File .fck\\fck.ps1 claude'" >/dev/null 2>&1 && return 0
    return 1
  fi
  case "$(uname -s)" in
    Darwin)
      osascript -e 'on run argv' -e 'tell application "Terminal" to do script "cd " & quoted form of (item 1 of argv) & " && bash .fck/fck.sh claude"' -e 'tell application "Terminal" to activate' -e 'end run' "$ROOT" >/dev/null 2>&1 && return 0 ;;
    *)
      [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || return 1                             # no desktop (SSH, server)
      if command -v gnome-terminal >/dev/null 2>&1; then gnome-terminal --working-directory="$ROOT" -- bash .fck/fck.sh claude >/dev/null 2>&1 && return 0; fi
      for t in konsole xfce4-terminal x-terminal-emulator xterm; do
        command -v "$t" >/dev/null 2>&1 && { (cd "$ROOT" && "$t" -e bash .fck/fck.sh claude >/dev/null 2>&1 &); return 0; }
      done ;;
  esac
  return 1
}
if ! open_window; then
  msg="Claude Code hit 100%. Keep going on your own model: bash .fck/fck.sh"
  command -v notify-send >/dev/null 2>&1 && notify-send "FCK usage limits" "$msg"
  command -v osascript >/dev/null 2>&1 && osascript -e "display notification \"$msg\" with title \"FCK usage limits\"" >/dev/null 2>&1
  printf '%s\n' "$msg" >&2
fi
exit 0
