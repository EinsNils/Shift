# ─────────────────────────────────────────────────────────────────────────────
# GitHub Ticket Importer - Issues zu Project Board hinzufuegen
#
# Verwendung:
#   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
#   .\add-to-project.ps1 -Repo "username/repo" -ProjectNumber 1
#
# Die Projektnummer steht in der Board-URL:
#   https://github.com/users/USERNAME/projects/NUMMER
# ─────────────────────────────────────────────────────────────────────────────

param(
    [Parameter(Mandatory=$true)]
    [string]$Repo,

    [Parameter(Mandatory=$true)]
    [int]$ProjectNumber
)

$owner    = $Repo.Split("/")[0]
$ErrorActionPreference = "Continue"

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    Write-Host "FEHLER: GitHub CLI nicht gefunden." -ForegroundColor Red
    exit 1
}

# GraphQL-Hilfsfunktion
function Invoke-GQL {
    param([string]$Query)
    $tmp = [System.IO.Path]::GetTempFileName() + ".json"
    [System.IO.File]::WriteAllText($tmp, (@{ query = $Query } | ConvertTo-Json -Depth 5), [System.Text.UTF8Encoding]::new($false))
    $result = gh api graphql --input $tmp 2>$null | ConvertFrom-Json
    Remove-Item $tmp -ErrorAction SilentlyContinue
    return $result
}

Write-Host ""
Write-Host "GitHub Ticket Importer - Add to Project" -ForegroundColor Cyan
Write-Host "Repository:    $Repo"
Write-Host "Projektnummer: $ProjectNumber"
Write-Host "-------------------------------------------"

# Project-ID per GraphQL holen (User-Project)
Write-Host ""
Write-Host "Project wird gesucht..." -ForegroundColor Yellow

$projectResult = Invoke-GQL "query { user(login: `"$owner`") { projectV2(number: $ProjectNumber) { id title } } }"
$projectId     = $projectResult.data.user.projectV2.id
$projectTitle  = $projectResult.data.user.projectV2.title

# Fallback: Org-Project versuchen
if (-not $projectId) {
    $projectResult = Invoke-GQL "query { organization(login: `"$owner`") { projectV2(number: $ProjectNumber) { id title } } }"
    $projectId     = $projectResult.data.organization.projectV2.id
    $projectTitle  = $projectResult.data.organization.projectV2.title
}

if (-not $projectId) {
    Write-Host "FEHLER: Project Nr. $ProjectNumber nicht gefunden." -ForegroundColor Red
    Write-Host "Tipp: Projektnummer steht in der URL:" -ForegroundColor Yellow
    Write-Host "  https://github.com/users/$owner/projects/NUMMER" -ForegroundColor Yellow
    exit 1
}

Write-Host "Gefunden: '$projectTitle'" -ForegroundColor Green

# Alle offenen Issues laden (paginiert)
Write-Host ""
Write-Host "Issues werden geladen..." -ForegroundColor Yellow

$allIssues = @()
$page = 1
do {
    $batch = gh api "repos/$Repo/issues?state=open&per_page=100&page=$page" 2>$null | ConvertFrom-Json
    $allIssues += $batch
    $page++
} while ($batch.Count -eq 100)

Write-Host "$($allIssues.Count) Issues gefunden." -ForegroundColor Green

# Issues zum Project hinzufuegen
Write-Host ""
Write-Host "Issues werden hinzugefuegt..." -ForegroundColor Yellow

$total   = $allIssues.Count
$count   = 0
$success = 0
$skipped = 0

foreach ($issue in $allIssues) {
    $count++
    $prefix  = "  [$count/$total]"
    $nodeId  = $issue.node_id

    $addResult = Invoke-GQL "mutation { addProjectV2ItemById(input: { projectId: `"$projectId`", contentId: `"$nodeId`" }) { item { id } } }"
    $itemId    = $addResult.data.addProjectV2ItemById.item.id

    if ($itemId) {
        Write-Host "$prefix OK: #$($issue.number) $($issue.title)" -ForegroundColor Green
        $success++
    } else {
        Write-Host "$prefix Uebersprungen: #$($issue.number) (bereits im Board)" -ForegroundColor DarkGray
        $skipped++
    }

    Start-Sleep -Milliseconds 200
}

Write-Host ""
Write-Host "-------------------------------------------"
Write-Host "Fertig!" -ForegroundColor Green
Write-Host "  Hinzugefuegt:  $success"
Write-Host "  Uebersprungen: $skipped"
Write-Host ""
Write-Host "Board: https://github.com/users/$owner/projects/$ProjectNumber"
Write-Host ""
