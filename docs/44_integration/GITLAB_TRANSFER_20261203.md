# Übertragung GitHub → GitLab – 03.12.2026

Auftrag von Heinz vom 03.12.2026: alles bisher Entwickelte 1:1 nach GitLab übertragen, künftig dort codieren und APKs
bauen. Dieses Dokument hält fest, was übertragen wurde, wie es geprüft wurde und was offen ist.

**Keine Freigabe, keine APK.** Übertragen wurden Git-Stände. Es lief keine Pipeline und kein Bau.

**Nachtrag vom selben Tag.** Heinz hat die Anweisung berichtigt: Es soll keinen Unterschied zwischen GitHub und GitLab
geben, beide erhalten jeden Commit; die nächste APK wird dort gebaut, wo der Bau gerade funktioniert. Die Regel steht in
`AGENTS.md`. Die Figuren sind inzwischen im privaten GitLab-Projekt `Ullmann27/imperathen-figuren-privat` gesichert
(ohne Anmeldung nicht lesbar, geprüft): Laufzeitdateien, Meshy-Originale, Bestellnachweise, seit 03.12.2026 auch die
neuen Dorfbewohner. Der erste Merge Request auf GitLab (!205) startete zwölf Jobs, die alle sofort mit
`ci_quota_exceeded` endeten: die Rechenminuten des GitLab-Kontos sind erschöpft. GitHub Actions laufen seit 03.12.2026
wieder.

## Ergebnis

Quelle `github.com/Ullmann27/Imperathen`, Ziel `gitlab.com/Ullmann27/Imperathen` (Projekt 89577832, öffentlich).
Beide Seiten wurden nach der Übertragung mit `git ls-remote` zurückgelesen und Commit für Commit verglichen.

| | GitHub | auf GitLab identisch | Anmerkung |
|---|---|---|---|
| Zweige | 346 | 342 | vor der Übertragung 210; 131 neu angelegt, 1 vorgespult |
| Tags | 16 | 16 | waren bereits gleich |
| Arbeitszweig `qa/imperathen-valdora-playable-kuwojo` | gleicher Commit | gleicher Commit | bei der Übertragung `6624d006`; danach folgt dieser Nachweis selbst |
| `refs/hoplite/*` (18) | übertragen | | Arbeitsstände eines früheren Werkzeugs |
| `refs/pull/*` (459) | – | – | GitHub-eigene Verweise; nicht übertragbar und nicht nötig, die Zweige liegen vor |

Übertragen mit `git push -o ci.skip` aus einer vollständigen Kopie (`git clone --mirror`), ohne Force-Push. Die
dadurch angelegten Pipelines stehen auf „übersprungen" und haben keine Laufzeit verbraucht.

## Vier Zweige sind auseinandergelaufen – nichts überschrieben

Beide Seiten haben dort eigene Commits. GitLabs Stand blieb unberührt; GitHubs Stand liegt zusätzlich unverändert
unter `sync/github-20261203/<Zweig>`.

| Zweig | nur GitHub | nur GitLab | Dateibaum gleich |
|---|---|---|---|
| `main` | 2 | 2 | nein (je zwei Dokumentations-Commits zum APK-Standard vom 30.11.) |
| `candidate/aeterna-i02-basket-20261128` | 2 | 2 | ja |
| `feature/chatgpt-apk-retention-20261130` | 145 | 53 | ja |
| `integration/github-gitlab-quality-local-apk-20261130` | 186 | 54 | nein |

Welche Seite bei `main` und beim Integrationszweig gelten soll, ist eine Entscheidung des Auftraggebers; ein
Zusammenführen wurde nicht vorgenommen.

43 Zweige gibt es nur auf GitLab (Prüf- und Übertragungszweige vom 28.11. bis 02.12.). Sie wurden nicht angefasst und
nicht nach GitHub zurückgetragen.

## Figuren: nicht übertragen

Die Figuren liegen in keinem der beiden Repositories. Sie sind private Dateien außerhalb der Versionsverwaltung:
Besetzung `story_*` (acht Figuren, vier Detailstufen), Bewegungspakete, der zivile Junge und Marcus, zusammen rund
260 MB Laufzeitdateien, dazu die Meshy-Originale.

Das GitLab-Projekt und seine Paketablage sind öffentlich lesbar (ohne Anmeldung geprüft). Ein Hochladen dorthin wäre
eine Veröffentlichung der privaten Originale. Das wurde nicht getan; es braucht eine Entscheidung über eine private
Ablage.

Folge für den APK-Bau auf GitLab: Eine Pipeline kann die Kampagnenbesetzung derzeit nicht beziehen. Ohne die Figuren
hält das Spiel die Szenen an (gewollte Sperre), ein vollständiger Bau ist dort also noch nicht möglich.

## Zugang

Git über HTTPS funktioniert mit dem in der Umgebung hinterlegten Zugang (Lesen und Schreiben belegt). Die
GitLab-Programmierschnittstelle nimmt diese Anmeldeform nicht an: öffentliche Abfragen gehen, angemeldete nicht.
Merge Requests lassen sich über Push-Optionen anlegen; Pipelines und Pakete sind öffentlich lesbar.

## Offen

1. Die vier auseinandergelaufenen Zweige, vor allem `main`: Solange sie verschieden sind, sind GitHub und GitLab nicht
   vollständig gleich. Angleichen geht nur mit einer Zusammenführung oder einem Überschreiben; beides ist ohne
   ausdrückliche Entscheidung von Heinz nicht erlaubt (kein Push auf `main`, kein Force-Push).
2. 43 Zweige gibt es nur auf GitLab. Sie wurden nicht nach GitHub getragen.
3. GitLab-Pipelines: erst wieder möglich, wenn Rechenminuten verfügbar sind. Kein Nachkauf ohne Heinz.
4. APK-Bau mit Besetzung: Ein Bau in der Cloud kann die privaten Figuren derzeit nicht beziehen; dafür braucht die
   Pipeline einen Lesezugang auf das private Figurenprojekt. Nicht eingerichtet.
