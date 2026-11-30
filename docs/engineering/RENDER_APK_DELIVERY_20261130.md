# IMPERATHEN: Render-Bau und APK-Download

Basis: GitHub-Commit bd4b711560ca798d6163f2f30682d41ebef2606a,
Aufgabenzweig ops/render-apk-delivery-20261130. Keine Runtime- oder
Gameplayänderung, kein Merge nach Main, keine Änderung laufender GitLab-Bauten.

Der bestehende Docker-Bau installiert die vorhandenen Blender-/Grafikwerkzeuge
und führt weiterhin cloud_workflow.py mit der unveränderten Originalrezeptur
aus. Standard bleibt release. Ein rotes Gate beendet den Bau; es gibt keinen
automatischen Wechsel auf playable-snapshot. Die vorhandene explizite Auswahl
dieses gesonderten Testwegs bleibt erhalten.

Der Quellcommit stammt ohne manuelles Schlüsselwort aus RENDER_GIT_COMMIT.
Eine vorhandene zusätzliche IMPERATHEN_EXPECTED_SOURCE_SHA muss weiter exakt
übereinstimmen. GitHub-Commit, Tree und materialisierte Dateien prüft der
bestehende Adapter unverändert. Docker-Werkzeuge werden nach beiden Lockdateien
separat zwischengespeichert und vor Wiederverwendung vollständig bytegeprüft.
BuildKit darf seinen Cache verwerfen; das erzeugt eine neue geprüfte Installation.

Nach bestandenem tatsächlichem APK-Bau werden die vorhandenen Produktbelege
erneut geprüft. apksigner liest die reale Signatur, aapt die reale Paket- und
Versionskennung. Nur APK, SHA-256-Datei, beschränkter Herkunftsnachweis und
Downloadseite gelangen ins Laufzeitimage. Keine Quellassets, Schlüssel oder
Buildlogs werden durch den HTTP-Server zugänglich. Große Downloads werden in
begrenzten Blöcken gestreamt; HEAD und einzelne Byte-Ranges erlauben Fortsetzung.

Eine bereits vorhandene Originalsignatur kann über die optionale Render-Secret-
Datei imperathen-signing.json als BuildKit-Mount verwendet werden. Deren JSON
enthält exakt die vier bestehenden IMPERATHEN_UPDATE_-Variablen:
KEYSTORE_B64, SIGNER_SHA256, KEY_ALIAS, KEY_PASSWORD jeweils mit vollem
Variablennamen. Werte gehören weder in Git noch in Chat, Docker-ARGs oder Logs.
Teilweise oder widersprüchliche Angaben werden abgewiesen. Es wird keine neue
Produktionssignatur erzeugt. Ohne Originalschlüssel bleibt das bestehende
Verhalten der Rezeptur erhalten: ausschließlich ein getrenntes
at.heinz.imperathen.qa-Paket. Damit wird keine Updatekompatibilität mit einer
früher separat signierten QA-App behauptet.

render.yaml bezeichnet den isolierten Aufgabenbranch; automatische Deployments
bleiben ausgeschaltet. Das Anlegen eines Dienstes kann bereits einen Initialbau
auslösen. Das am 30.11.2026 tatsächlich erschöpfte Workspace-Pipelinekontingent
ist ein Infrastrukturblocker. Diese Änderung nimmt keine Tarif- oder
Ausgabenbegrenzungsänderung vor.

## Tatsächlich geprüfter Umfang

python3 -B -m unittest discover -s tests -p render_delivery_test.py -v:
zehn bestandene Grenzprüfungen für rote Jobs, veränderte APK-Bytes, Pfadausbruch,
Erhalt früherer Ausgaben, begrenzte Statusausgabe, Teilkonfiguration des Signers,
Secret-Allowlist, tatsächliche Commitbindung und echte HTTP-HEAD/Range-Antworten.
Die kleinen Testdateien sind ausdrücklich keine APKs. Zusätzlich Python-Syntax
der drei geänderten bzw. neuen Programme geprüft.

Kein kompletter Docker-/Godot-/Android-Bau dieser Änderung ausgeführt, kein
neuer Render-Download und keine physische Geräteabnahme bestätigt.
Die Render-Ausgabe ersetzt nicht den bestehenden nach vollständigem Byte-Readback
verwalteten Fünfer-Downloadbestand oder die unabhängige lokale Quellsicherung.

## Verifizierte Plattformdokumentation

Am 30.11.2026 gelesen:

- https://render.com/docs/docker
- https://render.com/docs/docker-secrets
- https://render.com/docs/environment-variables

Render stellt Docker-Secret-Dateien über BuildKit-Mounts bereit; der Secret-ID
entspricht der Dateiname mit Unterstrichen statt Punkten. Deshalb verwendet
die Dockerfile imperathen-signing_json. Der vorhandene .dockerignore schließt
weiterhin alle Kontextdateien außer Dockerfile und .dockerignore aus.
