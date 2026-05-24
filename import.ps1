# ─────────────────────────────────────────────────────────────────────────────
# GitHub Ticket Importer
# Legt Labels, Milestones und Issues aus einer JSON-Datei an.
#
# Verwendung:
#   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
#   .\import.ps1 -Repo "username/repo"
#   .\import.ps1 -Repo "username/repo" -JsonFile "meine-tickets.json"
#
# Voraussetzungen:
#   - GitHub CLI: winget install --id GitHub.cli
#   - Eingeloggt:  gh auth login
# ─────────────────────────────────────────────────────────────────────────────

param(
    [Parameter(Mandatory=$true)]
    [string]$Repo,

    [Parameter(Mandatory=$false)]
    [string]$JsonFile = "tickets.json"
)

$ErrorActionPreference = "Continue"

# ── Voraussetzungen pruefen ───────────────────────────────────────────────────
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    Write-Host "FEHLER: GitHub CLI nicht gefunden." -ForegroundColor Red
    Write-Host "Installieren: winget install --id GitHub.cli" -ForegroundColor Yellow
    exit 1
}

if (-not (Test-Path $JsonFile)) {
    Write-Host "FEHLER: '$JsonFile' nicht gefunden." -ForegroundColor Red
    Write-Host "Tipp: Kopiere tickets.template.json zu tickets.json und befuelle sie." -ForegroundColor Yellow
    exit 1
}

$data = Get-Content $JsonFile -Raw -Encoding UTF8 | ConvertFrom-Json

Write-Host ""
Write-Host "GitHub Ticket Importer" -ForegroundColor Cyan
Write-Host "Projekt:    $($data.project.name)"
Write-Host "Repository: $Repo"
Write-Host "Datei:      $JsonFile"
Write-Host "-------------------------------------------"

# ── 1. Labels anlegen ────────────────────────────────────────────────────────
Write-Host ""
Write-Host "[1/3] Labels anlegen..." -ForegroundColor Yellow

foreach ($label in $data.project.labels) {
    $existing = gh label list --repo $Repo --json name 2>$null | ConvertFrom-Json | Where-Object { $_.name -eq $label.name }
    if ($existing) {
        Write-Host "  Vorhanden: $($label.name)" -ForegroundColor DarkGray
    } else {
        gh label create $label.name --repo $Repo --color $label.color --description $label.description 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "  OK: $($label.name)" -ForegroundColor Green
        } else {
            Write-Host "  Fehler: $($label.name)" -ForegroundColor Red
        }
    }
}

# ── 2. Milestones anlegen ─────────────────────────────────────────────────────
Write-Host ""
Write-Host "[2/3] Milestones anlegen..." -ForegroundColor Yellow

$milestoneNumbers = @{}

foreach ($ms in $data.project.milestones) {
    $allMs      = gh api "repos/$Repo/milestones" 2>$null | ConvertFrom-Json
    $existingMs = $allMs | Where-Object { $_.title -eq $ms.title }

    if ($existingMs) {
        Write-Host "  Vorhanden: $($ms.title) (Nr. $($existingMs.number))" -ForegroundColor DarkGray
        $milestoneNumbers[$ms.title] = [int]$existingMs.number
    } else {
        $result = gh api "repos/$Repo/milestones" `
            --method POST `
            --field "title=$($ms.title)" `
            --field "description=$($ms.description)" `
            --field "due_on=$($ms.due_on)" 2>$null | ConvertFrom-Json

        if ($result.number) {
            Write-Host "  OK: $($ms.title) (Nr. $($result.number))" -ForegroundColor Green
            $milestoneNumbers[$ms.title] = [int]$result.number
        } else {
            Write-Host "  Fehler: $($ms.title)" -ForegroundColor Red
        }
    }
}

# ── 3. Issues anlegen ────────────────────────────────────────────────────────
Write-Host ""
Write-Host "[3/3] Issues anlegen..." -ForegroundColor Yellow

$total = $data.issues.Count
$count = 0

foreach ($issue in $data.issues) {
    $count++
    $prefix = "  [$count/$total]"

    # Bereits vorhanden?
    $search = gh issue list --repo $Repo --search "$($issue.id) in:title" --json title 2>$null | ConvertFrom-Json
    if ($search.Count -gt 0) {
        Write-Host "$prefix Vorhanden: $($issue.id)" -ForegroundColor DarkGray
        continue
    }

    # Milestone-Nummer ermitteln
    $msTitle  = $data.project.milestones[$issue.milestone - 1].title
    $msNumber = $milestoneNumbers[$msTitle]

    # Payload als JSON in Temp-Datei
    $payload = @{
        title     = $issue.title
        body      = $issue.body
        labels    = $issue.labels
        milestone = $msNumber
    }

    $tmpJson = [System.IO.Path]::Combine([System.IO.Path]::GetTempPath(), "issue_$($issue.id).json")
    [System.IO.File]::WriteAllText($tmpJson, ($payload | ConvertTo-Json -Depth 5), [System.Text.UTF8Encoding]::new($false))

    $result = gh api "repos/$Repo/issues" --method POST --input $tmpJson 2>&1
    Remove-Item $tmpJson -ErrorAction SilentlyContinue

    if ($LASTEXITCODE -eq 0) {
        Write-Host "$prefix OK: $($issue.title)" -ForegroundColor Green
    } else {
        Write-Host "$prefix Fehler: $($issue.title)" -ForegroundColor Red
        Write-Host "         $result" -ForegroundColor DarkRed
    }

    Start-Sleep -Milliseconds 400
}

Write-Host ""
Write-Host "-------------------------------------------"
Write-Host "Import abgeschlossen!" -ForegroundColor Green
Write-Host ""
Write-Host "Issues: https://github.com/$Repo/issues"
Write-Host ""
