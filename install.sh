#!/usr/bin/env bash
# FCK USAGE LIMITS: sets up the switch in a project. macOS, Linux, Windows (Git Bash).
#   bash install.sh [your project folder, default: the current folder]
# Picks the best local model for your GPU (or set FCK_MODEL). Keeps everything already in your files. Safe to run twice.
set -euo pipefail
KIT="$(cd "$(dirname "$0")" && pwd)/kit"
T="$(cd "${1:-.}" && pwd)"
say() { printf '  %s\n' "$*"; }
nl() { [ -s "$1" ] && [ -n "$(tail -c 1 "$1")" ] && printf '\n' >> "$1"; return 0; }

# 1. read the computer. Speed comes from the GPU's own memory (VRAM). Apple chips share all of the RAM with the GPU.
RAM=0; VRAM=0; APPLE=
case "$(uname -s)" in
  Darwin)
    RAM=$(( ($(sysctl -n hw.memsize) + 536870912) / 1073741824 )); if [ "$(uname -m)" = arm64 ]; then APPLE=1; fi ;;
  MINGW*|MSYS*|CYGWIN*)
    RAM=$(awk '/^MemTotal:/ { printf "%d", ($2 + 524288) / 1048576 }' /proc/meminfo 2>/dev/null) || RAM=0
    VRAM=$(powershell.exe -NoProfile -Command '$m = 0; Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*" -ErrorAction SilentlyContinue | ForEach-Object { $p = $_."HardwareInformation.qwMemorySize"; try { if ($p -is [byte[]]) { $v = [BitConverter]::ToUInt64($p, 0) } else { $v = [uint64]$p } } catch { $v = 0 }; if ($v -gt $m) { $m = $v } }; [int][Math]::Floor($m / 1GB)' 2>/dev/null | tr -dc '0-9') || VRAM=0 ;;
  *)
    RAM=$(awk '/^MemTotal:/ { printf "%d", ($2 + 524288) / 1048576 }' /proc/meminfo 2>/dev/null) || RAM=0
    for f in /sys/class/drm/card*/device/mem_info_vram_total; do
      if [ -r "$f" ]; then v=$(( $(cat "$f") / 1073741824 )); if [ "$v" -gt "$VRAM" ]; then VRAM=$v; fi; fi
    done ;;
esac
if command -v nvidia-smi >/dev/null 2>&1; then
  n=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | tr -d '\r ' | grep -E '^[0-9]+$' | sort -n | tail -n 1) || n=0
  n=$(( ${n:-0} / 1024 )); if [ "$n" -gt "${VRAM:-0}" ]; then VRAM=$n; fi
fi
RAM=${RAM:-0}; VRAM=${VRAM:-0}

# 2. pick the model: official Ollama library models with tool calling, the biggest one that runs fast here
S4="qwen3.5:4b"; S9="qwen3.5:9b"; S27="qwen3.8:27b"; S35="qwen4"
if [ -n "$APPLE" ]; then
  HW="Apple chip, $RAM GB"
  if [ "$RAM" -ge 64 ]; then PICK=$S35; elif [ "$RAM" -ge 32 ]; then PICK=$S27; elif [ "$RAM" -ge 16 ]; then PICK=$S9; else PICK=$S4; fi
elif [ "$VRAM" -ge 6 ]; then
  HW="$VRAM GB GPU"
  if [ "$VRAM" -ge 40 ]; then PICK=$S35; elif [ "$VRAM" -ge 22 ]; then PICK=$S27; elif [ "$VRAM" -ge 10 ]; then PICK=$S9; else PICK=$S4; fi
else
  HW="no GPU, $RAM GB RAM"   # qwen4 has only 3B active weights per token, so on a CPU it runs about as fast as a 4B model if the RAM holds it
  if [ "$RAM" -ge 48 ]; then PICK=$S35; else PICK=$S4; fi
fi
PICK=${FCK_MODEL:-$PICK}
echo "FCK USAGE LIMITS: setting up $T ($HW)"

# 3. the handoff, with the local model on its LOCAL line
if [ ! -f "$T/HANDOFF.md" ]; then
  sed "s#^LOCAL:.*#LOCAL: $PICK#" "$KIT/HANDOFF.md" > "$T/HANDOFF.md"; say "HANDOFF.md    created, LOCAL: $PICK"
elif ! grep -q '^LOCAL:' "$T/HANDOFF.md"; then
  awk -v l="LOCAL: $PICK" 'NR == 1 { print l } { print } END { if (NR == 0) print l }' "$T/HANDOFF.md" > "$T/HANDOFF.md.fck-tmp" && mv "$T/HANDOFF.md.fck-tmp" "$T/HANDOFF.md"; say "HANDOFF.md    LOCAL: $PICK added"
else
  had=$(sed -n -E 's/^LOCAL:[[:space:]]*//p' "$T/HANDOFF.md" | head -n 1 | tr -d '\r' | sed -E 's/[[:space:]]+$//')
  if [ -n "$had" ]; then PICK=$had; say "HANDOFF.md    already there, LOCAL: $PICK kept (edit that line to change it)"
  else sed -E "s#^LOCAL:.*#LOCAL: $PICK#" "$T/HANDOFF.md" > "$T/HANDOFF.md.fck-tmp" && mv "$T/HANDOFF.md.fck-tmp" "$T/HANDOFF.md"; say "HANDOFF.md    LOCAL: $PICK filled in"; fi
fi

# 4. the rules every agent reads
if [ -f "$T/AGENTS.md" ] && grep -q '^## FCK USAGE LIMITS' "$T/AGENTS.md"; then say "AGENTS.md     rules already there"
else
  touch "$T/AGENTS.md"; nl "$T/AGENTS.md"; [ -s "$T/AGENTS.md" ] && printf '\n' >> "$T/AGENTS.md"
  cat "$KIT/AGENTS.md" >> "$T/AGENTS.md"; say "AGENTS.md     rules added"
fi

# 5. Claude Code reads AGENTS.md through CLAUDE.md, in the cloud and on the local model
if [ -L "$T/CLAUDE.md" ]; then say "CLAUDE.md     is a link, left as it is. Make sure it reaches AGENTS.md"
elif [ -f "$T/CLAUDE.md" ] && grep -q '^@AGENTS.md' "$T/CLAUDE.md"; then say "CLAUDE.md     already imports AGENTS.md"
elif [ -f "$T/CLAUDE.md" ]; then { printf '@AGENTS.md\n\n'; cat "$T/CLAUDE.md"; } > "$T/CLAUDE.md.fck-tmp" && mv "$T/CLAUDE.md.fck-tmp" "$T/CLAUDE.md"; say "CLAUDE.md     @AGENTS.md added on top"
else printf '@AGENTS.md\n' > "$T/CLAUDE.md"; say "CLAUDE.md     created: @AGENTS.md"; fi

# 6. the switch: .fck/fck.sh (and fck.ps1 for PowerShell)
mkdir -p "$T/.fck"
cp "$KIT/fck.sh" "$KIT/fck.ps1" "$KIT/guard.json" "$T/.fck/"; chmod +x "$T/.fck/fck.sh"; printf '.fired\n' > "$T/.fck/.gitignore"
say ".fck/         fck.sh + fck.ps1 + guard.json"

# 7. the trigger: Claude Code's StopFailure hook (matcher rate_limit) runs the switch at 100%
mkdir -p "$T/.claude"
S="$T/.claude/settings.json"
if [ -f "$S" ] && grep -Eq '\.fck[/\\]+fck\.(sh|ps1)' "$S"; then say "settings.json switch already there"
elif [ ! -f "$S" ]; then cp "$KIT/hook.json" "$S"; say "settings.json created with the switch"
else
  m=""
  if command -v node >/dev/null 2>&1; then
    m=$(node -e 'const fs = require("fs"), [a, b] = process.argv.slice(1), s = JSON.parse(fs.readFileSync(a, "utf8")), k = JSON.parse(fs.readFileSync(b, "utf8")); s.hooks = s.hooks || {}; s.hooks.StopFailure = (s.hooks.StopFailure || []).concat(k.hooks.StopFailure); process.stdout.write(JSON.stringify(s, null, 2))' "$S" "$KIT/hook.json" 2>/dev/null) || m=""
  fi
  if [ -z "$m" ] && command -v python3 >/dev/null 2>&1; then
    m=$(python3 -c 'import json, sys; s = json.load(open(sys.argv[1], encoding="utf-8")); k = json.load(open(sys.argv[2], encoding="utf-8")); s.setdefault("hooks", {}).setdefault("StopFailure", []).extend(k["hooks"]["StopFailure"]); print(json.dumps(s, indent=2))' "$S" "$KIT/hook.json" 2>/dev/null) || m=""
  fi
  if [ -n "$m" ]; then printf '%s\n' "$m" > "$S"; say "settings.json switch added, the rest kept"
  else say "settings.json could not merge it here (no node or python3). Copy the StopFailure block from kit/hook.json into $S"; fi
fi

# 8. what is left on this computer
echo
if ! command -v ollama >/dev/null 2>&1; then
  echo "Next: install Ollama 0.40.21 or newer (ollama.com/download), set its context to 64k, then: ollama pull $PICK and check it: bash .fck/fck.sh check"
else
  have=$(ollama list 2>/dev/null | awk 'NR > 1 { print tolower($1) }') || have=""
  want=$(printf '%s' "$PICK" | tr 'A-Z' 'a-z'); case "$want" in *:*) ;; *) want="$want:latest" ;; esac
  if printf '%s\n' "$have" | grep -qx "$want"; then echo "Ollama has $PICK. Set its context to 64k if you haven't, then check it: bash .fck/fck.sh check"
  else echo "Next: set Ollama's context to 64k, then: ollama pull $PICK and check it: bash .fck/fck.sh check"; fi
fi
echo "Ready. At 100% Claude Code opens the local window by itself. Codex: bash .fck/fck.sh codex"
