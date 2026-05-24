# GitHub Ticket Importer

Ein wiederverwendbares PowerShell-Tool zum automatischen Anlegen von GitHub Issues, Labels, Milestones und Project Boards aus einer JSON-Datei.

---

## Schnellstart

```powershell
# 1. Template kopieren und bearbeiten
Copy-Item tickets.template.json tickets.json

# 2. Import starten
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\import.ps1 -Repo "username/repo-name"

# 3. Issues zum Board hinzufuegen
.\add-to-project.ps1 -Repo "username/repo-name" -ProjectNumber 1
```

---

## Voraussetzungen

**GitHub CLI installieren:**
```powershell
winget install --id GitHub.cli
```
Download: https://cli.github.com

**Einloggen:**
```powershell
gh auth login
```

---

## Dateien

| Datei | Beschreibung |
|---|---|
| `import.ps1` | Legt Labels, Milestones und Issues an |
| `add-to-project.ps1` | Fuegt Issues zu einem bestehenden Board hinzu |
| `tickets.template.json` | Vorlage fuer eigene Tickets |
| `tickets.json` | Deine persoenliche Ticket-Datei (per .gitignore ausgeschlossen) |

---

## Eigene Tickets anlegen

Kopiere `tickets.template.json` zu `tickets.json` und passe sie an:

```powershell
Copy-Item tickets.template.json tickets.json
```

`tickets.json` wird durch `.gitignore` automatisch vom Repository ausgeschlossen — deine Projektdaten bleiben privat.

---

## JSON-Struktur

```json
{
  "project": {
    "name": "Mein Projekt",
    "labels": [
      { "name": "epic:frontend", "color": "185FA5", "description": "Frontend-Aufgaben" }
    ],
    "milestones": [
      { "title": "Phase 1", "description": "Beschreibung", "due_on": "2025-09-01T00:00:00Z" }
    ]
  },
  "issues": [
    {
      "id": "FE-001",
      "title": "[FE-001] Mein erstes Ticket",
      "body": "## Beschreibung\n...\n\n## Akzeptanzkriterien\n- [ ] Kriterium 1",
      "labels": ["epic:frontend", "priority:high"],
      "milestone": 1
    }
  ]
}
```

### Farben fuer Labels

Hex-Farbcodes ohne `#` angeben, z.B. `"color": "185FA5"`.

### Milestone-Referenz

Das Feld `"milestone": 1` verweist auf den Index im `milestones`-Array (1 = erster Eintrag).

---

## Verwendung

### Issues importieren

```powershell
.\import.ps1 -Repo "username/repo"

# Mit eigener JSON-Datei
.\import.ps1 -Repo "username/repo" -JsonFile "meine-tickets.json"
```

Der Script erkennt bereits vorhandene Labels, Milestones und Issues automatisch und ueberspringt sie.

### Issues zum Project Board hinzufuegen

Board zuerst manuell unter `https://github.com/username/repo/projects` anlegen, dann:

```powershell
.\add-to-project.ps1 -Repo "username/repo" -ProjectNumber 1
```

Die Projektnummer steht in der Board-URL:
```
https://github.com/users/username/projects/1
                                           ↑
```

---

## Hinweise

- Der Import pausiert 400ms zwischen Issues um das GitHub Rate-Limit zu schonen
- Bereits vorhandene Issues werden uebersprungen – der Script kann problemlos mehrfach ausgefuehrt werden
- Funktioniert sowohl mit User-Repositories als auch mit Organization-Repositories
