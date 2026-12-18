# Runner-Wächter

Bricht in einem privaten Repo CI-Läufe ab, deren Jobs zu lange auf einen eigenen Runner
(self-hosted) warten. GitHub selbst täte das erst nach 24 Stunden.

Alle 10 Minuten prüft ein Cron-Workflow, ob ein Job länger als 20 Minuten wartet und **kein** Job
läuft (sonst arbeiten die Runner nur die Schlange ab). Dann bricht er den Lauf ab und endet selbst
rot, damit GitHub eine Mail schickt. Cron-Läufe starten bei GitHub manchmal verspätet.

## Einrichten

Secrets in diesem Repo (Settings → Secrets and variables → Actions):

| Secret | Inhalt |
|---|---|
| `ZIEL_REPO` | `besitzer/name` des überwachten Repos |
| `WAECHTER_TOKEN` | fine-grained Token, nur für dieses eine Repo, nur **Actions: Read and write** |

Danach den Workflow unter Actions einschalten und einmal von Hand starten.

## Betrieb

- **Token abgelaufen:** Der Wächter endet rot mit „Token abgelaufen?“. Neues Token als
  `WAECHTER_TOKEN` hinterlegen.
- **Nach 60 Tagen ohne Aktivität** in diesem Repo schaltet GitHub den Cron ab. Zu sehen unter
  Actions → Wächter. Einschalten: dort „Enable workflow“ oder `gh workflow enable waechter.yml`.
- Das Repo ist öffentlich, damit es keine Actions-Minuten kostet. Die Ausgabe enthält darum nur
  Anzahlen, nichts aus dem überwachten Repo.
