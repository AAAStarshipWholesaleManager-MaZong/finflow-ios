param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet('quick', 'unit', 'ui', 'archive', 'bootstrap', 'help')]
    [string]$Action,

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Rest
)

$ErrorActionPreference = 'Stop'
$git = Get-Command git -ErrorAction SilentlyContinue
if (-not $git) {
    Write-Error 'git is required (Git for Windows also provides Git Bash).'
    exit 1
}
$gitRoot = Split-Path (Split-Path $git.Source -Parent) -Parent
$bash = Join-Path $gitRoot 'bin\bash.exe'
if (-not (Test-Path -LiteralPath $bash)) {
    Write-Error "Git Bash not found at $bash"
    exit 1
}

$bashArgs = @((Join-Path $PSScriptRoot 'remote-ios.sh'), $Action)
if ($Rest) {
    $bashArgs += $Rest
}
& $bash @bashArgs
exit $LASTEXITCODE
