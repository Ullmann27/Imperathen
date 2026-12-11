# Lokaler Android-Bau: bestätigter Netzwerkfehler und enge Adapterreparatur

Stand: 30. November 2026. Die Originalbelege liegen unter
`evidence/local_build_continuation_20261130/`. Dieser Bericht ist keine
APK-, Spiel-, Geräte- oder Zweiplattformfreigabe.

## Tatsächlich ausgeführter unveränderter Bau

Der lokale Adapter wurde mit `--provider local --recipe release --kind build`
auf dem vollständigen GitHub-Commit
`ae9321e4779555e9b10c69d1fd42231945e1c98e` ausgeführt. Der tatsächliche Tree ist
`a01056f99b51a9ecd5efed2a769fa5337a303b6a`. GitHub bestätigte diese Zuordnung
unabhängig; der vorhandene Quellenprüfer las alle 6.026 materialisierten
Git-Einträge einschließlich ihrer Dateimodi und Blobbytes. In diesem konkreten
Stand waren keine LFS-Zeiger oder Submodule enthalten. Externe Baueingänge sind
damit noch nicht vollständig abgenommen.

| Originalschritt | Tatsächliches Ergebnis |
|---|---|
| Kanonische Quellen und Nullstand-Preflight | Bestanden |
| Exakt gepinnte Taberna-/Fabrica-Originale | Bestanden |
| Android-Werkzeugtests | 298/298 bestanden |
| Paketisolation, zusätzlich separat ausgeführt | 3/3 bestanden; bereits in den 298 enthalten |
| Blender und benötigte Pythonmodule | Echte Blender-4.3.2-/NumPy-Probe bestanden |
| `Stage exact owner story models for Android QA` | Erster verpflichtender Fehler |
| Nachfolgende native Prüfungen und APK-Export | Wegen Pflichtfehler nicht ausgeführt |

Der vorherige Testfixture-Abbruch ist damit auf diesem tatsächlichen Bau
überwunden. Der neue Abbruch erfolgte in
`tools/characters/stage_owner_runtime.py` beim Download des exakt benannten
Sextus-Archivs: `socket.gaierror: [Errno -3] Temporary failure in name resolution`.
Der vollständige ursprüngliche Trace und alle Schrittstatus bleiben erhalten.

Die Originalworkflowdatei bleibt bytegleich, SHA-256
`7844e1b4ff7a0f1480c09e0480d17d18df22101ebf563d62871d88021857da29`.
Die vollständig erneut gelesene Toolchain blieb auch nach dem Lauf unverändert,
Receipt-SHA-256
`0710b037f9bdb341eb0a7513eb1703ff39d455ddcf7eaa894e5644f8eea4f4c8`.

## Ursache und reale Gegenprobe

Der Host stellt seine bestehende Netzwerkroute über die üblichen Proxyvariablen
bereit. Der Hauptprozess konnte die kanonische GitHub-API tatsächlich lesen.
`cloud_workflow.py` entfernte aber sämtliche acht Proxyvariablen aus der
Umgebung seiner regulären Workflow-Unterprozesse. Der anschließende
Sextus-Download lief deshalb ohne die vorhandene Hostkonfiguration und
scheiterte an der Namensauflösung.

Zwei eng begrenzte reale HEAD-Proben bestätigten denselben gepinnten Eingang:

1. Die unveränderte bestehende Hostumgebung lieferte HTTP 200.
2. Der tatsächliche, unten reparierte `job_environment`-Unterprozess lieferte
   ebenfalls HTTP 200; die übrigen API- und CI-Zugangsdaten waren dort nicht vorhanden.

Beide Antworten nannten `Content-Length: 9113619`. Es wurden keine Archivbytes
heruntergeladen und daher keine neue Archiv-SHA-Abnahme behauptet. Es gab
keine Domainablehnung und keinen Wechsel auf eine andere Route. Proxywerte und
Zugangsdaten werden weder in den Nachweisen noch im Adapter protokolliert.
Die Herkunft bleibt an `docs/20_meshy_assets/SEXTUS_RUNTIME_CANDIDATE.json`
gebunden, einschließlich des unveränderten Archiv-SHA-256
`b34a1fb301fa494fbb0f315ec33787ed2d2b4ac6e56f3041c0665413aab914fe`.

## Enger Reparaturumfang und Regressionen

Die einzige Änderung im Produktwerkzeug erweitert `SAFE_ENV` um die bereits
vom Host gesetzten Namen `HTTP_PROXY`, `HTTPS_PROXY`, `ALL_PROXY`, `NO_PROXY`
und ihre Kleinschreibungen. Werte werden unverändert übernommen. Fehlende
Variablen werden nicht erzeugt. Es gibt keine frei wählbare neue Proxyroute,
keine Ausnahme für fehlgeschlagene Downloads und keine Änderung an
Quellbindung, Originalrezept, Ressourcenpins oder Pflichtgates.

Die drei ergänzten Regressionen prüfen:

- Einen echten Python-Unterprozess für Release und Testkandidat: sämtliche
  vorhandenen Standardvariablen erreichen das Werkzeug; auch die tatsächliche
  Proxyauswertung von `urllib.request` behält ihre normale Priorität.
  `CI_TOKEN`, `CI_JOB_TOKEN`, GitHub-/GitLab-/Meshy-/OpenAI-Tokens,
  AWS-Zugangsdaten und ein sonstiges Secret bleiben ausgeschlossen.
- Ohne Hostproxyvariablen wird keine Route erfunden.
- Die vollständige bestehende Release-Signaturzuordnung bleibt möglich,
  während der Testkandidat die Produktionssignatur weiterhin ablehnt.

Die neue Unterprozessregression scheiterte zuerst gegen den ursprünglichen
Adapter in beiden Rezepten. Nach der engen Korrektur bestand die vollständige
Cloudadaptersuite mit **25/25 Tests** statt bisher 22. Die vorhandenen
Negativtests für veränderte Workflows, fehlende Eingänge, falsche Herkunft,
Signaturen und Abbruch nach Pflichtfehler bleiben erhalten. Diese Tests sind
Werkzeugprüfungen und ersetzen keinen neuen vollständigen Android-Bau auf dem
noch zu veröffentlichenden Reparaturcommit.

## Lokale Grenzen bleiben nachvollziehbar

Die frische detached Worktree wurde aus vorhandenen Gitobjekten vollständig
offline materialisiert. Nur ihre eigene `config.worktree` wurde auf
`core.sparseCheckout=false` und `remote.origin.promisor=false` gesetzt; die
ursprüngliche gemeinsame Checkout-Konfiguration blieb erhalten. Der vorhandene
vollständige Objektbestand wurde ausschließlich über eine prozesslokale
Alternativbindung verwendet. Es wurde keine gemeinsame Alternates-Datei erzeugt.

Ein vorheriger fehlgeschlagener Promisor-Nachladeversuch hinterließ einen
eigenen unvollständigen temporären Pack. Nach beendetem Versuch wurde exakt
dieser anhand von Zeit, Größe und SHA-256 identifiziert und entfernt:
399.458.304 Bytes freigegeben. Keine gültigen Gitobjekte, Quellen, APKs oder
fremden Dateien wurden gelöscht. Fehler und Bereinigung besitzen separate
Originalbelege.

Beim eigentlichen Bau blieb der Ressourcenwächter ohne Eingriff: mindestens
2.161.549.312 Bytes verfügbarer RAM und 2.910.474.240 Bytes freier Platz auf
dem Bauvolume. Die unabhängig erneut ausgeführte native Probe bleibt trotzdem
rot: Bereits `socket(AF_UNIX, SOCK_STREAM)` wird mit EPERM verweigert; Xvfb
kann keinen Listening-Socket anlegen. Die Framebuffer-Pflichtprüfung wurde
nicht entfernt. Dieser Bau erreichte sie wegen des früheren Netzwerkfehlers
noch nicht.

Es wurden keine Änderungen nach `main` übernommen, keine Remoteveröffentlichung
aus diesem Arbeitsblock ausgelöst und keine neue APK erzeugt.

## Verlustfreie Ablage originaler Diagnoseausgaben

Die beiden Originalprotokolle `framebuffer_xvfb.log` und `proxy_reproduction_before.log` enthalten vom Werkzeug ausgegebene Leerzeichen am Zeilenende. Ihre vollständigen unveränderten Bytes sind in gleichnamigen `.log.json`-Containern erhalten. Das UTF-8-Feld `text` rekonstruiert die Originaldatei; ursprüngliche Größe und SHA-256 sowie Containergröße und -hash stehen in der Quittung. Quellcode und Testergebnisse wurden dadurch nicht verändert.
