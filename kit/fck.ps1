# FCK USAGE LIMITS: keeps your agent working on a model on your own computer (Windows PowerShell).
#   powershell -ExecutionPolicy Bypass -File .fck\fck.ps1            Claude Code on your local model, picks up HANDOFF.md
#   powershell -ExecutionPolicy Bypass -File .fck\fck.ps1 codex      Codex on your local model (its --oss mode)
#   powershell -ExecutionPolicy Bypass -File .fck\fck.ps1 opencode   OpenCode on your local model
#   powershell -ExecutionPolicy Bypass -File .fck\fck.ps1 mix        Claude Code on your local model next to your cloud agent
#   powershell -ExecutionPolicy Bypass -File .fck\fck.ps1 check      Is Ollama running, is the model pulled, does it fit your GPU
#   hook   Claude Code runs this by itself when a turn ends on a usage limit
# The model is the LOCAL line of HANDOFF.md (or FCK_MODEL). Nothing here spends cloud tokens.
param([string]$Mode = 'claude')

$Root = Split-Path -Parent $PSScriptRoot
$H = Join-Path $Root 'HANDOFF.md'
$M = $null
if (Test-Path -LiteralPath $H) {
  $l = [IO.File]::ReadAllLines($H) | Where-Object { $_ -match '^LOCAL:' } | Select-Object -First 1
  if ($l) { $M = ($l -replace '^LOCAL:\s*', '').Trim() }
}
if ($env:FCK_MODEL) { $M = $env:FCK_MODEL }
if (-not $M) { $M = 'qwen3.5:9b' }

$Go = "Pick it up. Read HANDOFF.md, then run git status and git diff. Finish the NOW step first (the files may be ahead of the handoff), then do the NEXT steps in order. After every finished step rewrite HANDOFF.md in its own format, one line per key: move the step to DONE with its proof, set NOW and NEXT, and set LAST to you, $M and the time. When NEXT is empty, stop and tell me what you did. Never commit or push."
$GoMix = 'Pick it up local. A cloud agent is working next to you. Read HANDOFF.md. Do only the NEXT steps tagged [local], one at a time, and never edit a file the NOW step is working on. After each one, move it to DONE in HANDOFF.md with its proof. Stop when no [local] step is left. Never commit or push.'

function Need($cmd, $hint) {
  if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { "FCK: $cmd is not installed. $hint"; exit 1 }
}

switch ($Mode) {
  { $_ -eq 'claude' -or $_ -eq 'mix' } {
    Need 'ollama' 'Get it at https://ollama.com/download'
    Need 'claude' 'Get Claude Code at https://code.claude.com'
    Set-Location -LiteralPath $Root
    $go = $Go; if ($Mode -eq 'mix') { $go = $GoMix }
    $env:FCK_LOCAL = '1'
    # a light Claude Code for a 64k local model: core tools only, no MCP servers, no skills or slash commands
    $a = @('--tools', 'Bash,PowerShell,Read,Edit,Write,Glob,Grep', '--strict-mcp-config', '--disable-slash-commands')
    if (Test-Path -LiteralPath '.fck\guard.json') { $a += @('--settings', '.fck/guard.json') }   # the guard: no commit, push, git config or Remove-Item
    & ollama launch claude --model $M --yes '--' @a $go
    $rc = $LASTEXITCODE
    if ($rc -ne 0) { "FCK: the local window stopped (code $rc). Check the model: powershell -ExecutionPolicy Bypass -File .fck\fck.ps1 check" }
    exit $rc
  }
  'codex' {
    Need 'ollama' 'Get it at https://ollama.com/download'
    Need 'codex' 'Get Codex CLI at https://developers.openai.com/codex'
    Set-Location -LiteralPath $Root
    $env:FCK_LOCAL = '1'
    & codex --oss --local-provider ollama -m $M -c model_context_window=65536 $Go
    exit $LASTEXITCODE
  }
  'opencode' {
    Need 'ollama' 'Get it at https://ollama.com/download'
    Set-Location -LiteralPath $Root
    $env:FCK_LOCAL = '1'
    "FCK: opening OpenCode on $M. Say: pick it up"
    & ollama launch opencode --model $M
    exit $LASTEXITCODE
  }
  'check' {
    "local model: $M"
    if (-not (Get-Command ollama -ErrorAction SilentlyContinue)) { 'Ollama is not installed: https://ollama.com/download'; exit 0 }
    $list = @(ollama list 2>$null)
    if ($LASTEXITCODE -ne 0) { 'Ollama is installed but not running. Open the Ollama app from the Start menu and try again'; exit 0 }
    $w = $M.ToLower(); if ($w -notmatch ':') { $w += ':latest' }
    if (@($list | Select-Object -Skip 1 | ForEach-Object { ($_ -split '\s+')[0].ToLower() }) -notcontains $w) { "not pulled yet. Run: ollama pull $M"; exit 0 }
    'pulled. Loading it to see where it runs...'
    $u = 'http://127.0.0.1:11434'
    if ($env:OLLAMA_HOST) { $u = $env:OLLAMA_HOST -replace '0\.0\.0\.0', '127.0.0.1'; if ($u -notmatch '^https?://') { $u = "http://$u" } }
    try { Invoke-RestMethod -Method Post -Uri "$u/api/generate" -Body (@{ model = $M } | ConvertTo-Json) -ContentType 'application/json' -TimeoutSec 600 | Out-Null } catch { }
    $on = 'unknown'; $ctx = ''
    foreach ($row in @(ollama ps 2>$null | Select-Object -Skip 1)) {
      $c = @($row -split '\s+' | Where-Object { $_ })
      if ($c.Count -gt 0 -and $c[0].ToLower() -eq $w) {
        for ($i = 1; $i -lt $c.Count; $i++) { if ($c[$i] -match '^(GPU|CPU|CPU/GPU)$') { $on = $c[$i - 1] + ' ' + $c[$i]; if ($i + 1 -lt $c.Count) { $ctx = $c[$i + 1] } } }
      }
    }
    "runs on: $on   context: $ctx"
    if ($ctx -match '^\d+$' -and [int]$ctx -lt 65536) { "context is $ctx. Set Ollama's context to 64k (README, Set it up), restart Ollama and run this again"; exit 0 }
    if ($on -eq '100% GPU') { 'ready: it fits your GPU with a 64k context' }
    elseif ($on -eq '100% CPU') { 'it runs on the CPU only, so it is slow. A GPU makes it fast' }
    elseif ($on -like '*CPU/GPU') { 'part of it runs on the CPU, so it is slower. For speed put a smaller model on the LOCAL line of HANDOFF.md' }
    exit 0
  }
  'hook' { }
  default { 'usage: powershell -ExecutionPolicy Bypass -File .fck\fck.ps1 [claude|codex|opencode|mix|check]'; exit 1 }
}

# ---- hook: Claude Code just hit its usage limit ----
try { [void][Console]::In.ReadToEnd() } catch { }
if ($env:FCK_LOCAL -or ($env:ANTHROPIC_BASE_URL -match 'localhost|127\.0\.0\.1')) { exit 0 }     # already on the local model
if (-not (Test-Path -LiteralPath $H)) { exit 0 }
$now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$fired = Join-Path $PSScriptRoot '.fired'
$last = [long]0
if (Test-Path -LiteralPath $fired) { [void][long]::TryParse(([IO.File]::ReadAllText($fired)).Trim(), [ref]$last) }
if ($last -gt 0 -and ($now - $last) -lt 600) { exit 0 }                                         # one window per limit, not one per retry
[IO.File]::WriteAllText($fired, "$now`n")

# stamp the LAST line of the handoff (add it if it's missing)
$line = "LAST: Claude Code hit its usage limit at $(Get-Date -Format 'yyyy-MM-dd HH:mm'). Switched to $M on this computer."
$out = New-Object System.Collections.Generic.List[string]
$done = $false
foreach ($x in [IO.File]::ReadAllLines($H)) { if (-not $done -and $x -match '^LAST:') { $out.Add($line); $done = $true } else { $out.Add($x) } }
if (-not $done) { $out.Add($line) }
[IO.File]::WriteAllLines($H, $out.ToArray(), (New-Object System.Text.UTF8Encoding $false))

# open a new window: the same Claude Code, now on the local model, picking it up
if ($env:FCK_DRY) { "would open: Claude Code on $M in $Root"; exit 0 }
Start-Process powershell -WorkingDirectory $Root -ArgumentList '-NoExit -ExecutionPolicy Bypass -File .fck\fck.ps1 claude'
exit 0
