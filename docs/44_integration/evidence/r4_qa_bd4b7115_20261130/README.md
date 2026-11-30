# R4: unabhängige QA- und Rendernachweise vom 30. November 2026

## Quellenbindung

Geprüfte Produktrevision: `bd4b711560ca798d6163f2f30682d41ebef2606a`, Tree
`640953bca90846de5c4d1bcfa2d97030c7097c26`. Version `0.8.0-cloud-20261130.4`,
Code `2026113004`. GitLab-Steuercommit: `e9418cdba5cea41711785749e27629e9254bceb7`.
Die beiden GitHub-Produktrefs bleiben während der laufenden Prüfung auf dieser
Revision. Dieser getrennte Nachweisbranch ändert keine Produktdatei und erteilt
keine Releasefreigabe.

## Tatsächlich abgeschlossene Renderprüfung

[Visualjob 18490444493](https://gitlab.com/Ullmann27/Imperathen/-/jobs/18490444493)
endete am 30.11.2026 um 14:14:09.335 UTC erfolgreich. Das vollständige bestehende
Visualrezept erzeugte sechs tatsächliche Stadtansichten: Markt, Forum und Mauerwerk,
jeweils High und Very High. Beide nativen Berichte nennen die oben gebundene
Produktrevision, `failures=[]` und einen sauberen Szenenabbau. Das tatsächlich
ausgeführte Capture-Script prüft 1280 × 720 Pixel vor Speicherung und verlangt
genau drei Bilder pro Profil vor dem PASS.

Der vorhandene Workplace-/Routentest bestand 2.477 Kontrollen ohne Fehler. Er
legte 78,83 Meter zurück; beide geprüften Bewohner überquerten die Brücke. Zwei
Original-Arbeitsplätze wurden erfolgreich gebacken. Diese Werte belegen den
jeweiligen automatisierten Prüfstand, keine reale Android-Bildrate.

Das GitLab-ZIP ist laut tatsächlicher Metadaten 7.668.113 Bytes groß. Es konnte
hier nicht heruntergeladen werden: Die Anbindung bietet keinen Job-Artefaktdownload,
der reguläre anonyme Download antwortete mit HTTP 404. Daher wurden keine PNG-Bytes
lokal gelesen oder visuell bewertet. Die im Beleg enthaltenen PNG-Hashes stammen
aus den tatsächlichen Rendererberichten. Sichtbare Kunstqualität, Fold7-Geräteprüfung
und strenge vollständige Bewegungsabnahme bleiben offen.

## Laufender APK-Job zu diesem Nachweisstand

[QA-Job 18490444491](https://gitlab.com/Ullmann27/Imperathen/-/jobs/18490444491)
ist noch aktiv. Alle 22 verpflichtenden Gameplaygruppen einschließlich
`fabrica_r4_runtime` und `authored_workplace_bellows` sowie alle elf
CharacterCore-Gruppen sind im fortlaufend gelesenen Trace als bestanden belegt.
Der Motion-Producer meldete am 30.11.2026 um 14:36:54 UTC ebenfalls PASS.
Das abschließende strenge Gate, der APK-Export, die Paketvalidierung und die
Veröffentlichung müssen ihre eigenen Ergebnisse liefern. Ein fertiger APK-Download
wird in diesem Zwischenstand noch nicht behauptet.

## Dateien und Lesbarkeit

`visual/visual-trace.redacted.log.gz` enthält den vollständigen gelesenen Visualtrace.
Das unveränderte Vorbereitungsmanifest bindet sowohl die gespeicherte Gzip-Datei
als auch den exakt daraus wiederherstellbaren Text `visual-trace.redacted.log`;
der große Text wird im Repository ausschließlich komprimiert aufbewahrt.
Entfernt wurde genau ein neun Zeichen langer Artefakt-Upload-Tokenwert, ersetzt
durch `[REDACTED_UPLOAD_TOKEN]`. Alle übrigen Zeilen, Messwerte, Hashes und offenen
Reviewmarker sind erhalten. Das Original blieb separat gesichert.

Der Beobachtungsbeleg trennt tatsächliche Prozess-/Bildberichte, GitLab-Metadaten
und nicht gelesene Artefaktinhalte. `capture-script-binding.json` bindet die
Dimensions- und PASS-Bedingungen an den tatsächlich geprüften Quellcommit.
`publication/` hält die zuvor erfolgte Veröffentlichung und die exakten Inhalte
fest; dortige Zustände sind als zum jeweiligen Zeitpunkt erstellte Belege zu lesen.

`checks/readback_qa_registry.py` ist die zusätzliche anonyme vollständige
Downloadprüfung für genau diesen späteren QA-Kandidaten. Sie speichert keine
APK-Kopie, sondern prüft alle Bytes per SHA256 und bindet die dazu veröffentlichten
Bau-, Validator- und Signaturquittungen. Das Vorhandensein des Prüfers ist kein
Nachweis seiner schon erfolgreichen Ausführung.
