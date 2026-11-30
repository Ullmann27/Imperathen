# IMPERATHEN: R4-Laufzeit und überprüfbarer Android-Prüfbau

Stand: 30. November 2026. Dieser Abschnitt setzt die beiden vorausgehenden
Arbeitsstränge auf der bestehenden GitHub-Grundlage fort. Er dokumentiert die
tatsächlich geretteten Quellen, neue Prüfungen und noch offene Produktabnahmen.

## Gemeinsame Quelle und erhaltene Originale

Ausgangsrevision ist `033c143c7049b450bca1e0bc9fd2b57e933f9353`. Die vollständigen
zehn Fabrica-R4-Originale wurden aus 29 Teilen reproduziert und nach Speicherung
auf GitHub vollständig zurückgelesen: 50.452.264 Bytes, sämtliche Größen, SHA256
und Git-Blob-IDs stimmen. Der ursprüngliche Archiv- und Quellenbestand bleibt
erhalten. Nach dem Ausfall der lokalen Umgebung wurde der gestagte R4-Dateibaum
aus dem vorhandenen Git-Index bytegenau gerettet; kein fehlender Code wurde geraten.

| Erhaltener Teilstand | Commit |
|---|---|
| Zurückgelesene R4-Originalteile | `bed753e3b6ae52bc378d5979030c9075210d9f2b` |
| Exakter wiederhergestellter R4-Quellbaum | `7d2a95fca08c0210b4f5750d11ded31404199af7` |
| Geprüfte lokale Marcus-Blender-Wiederverwendung | `554e030a3943301fcb9fc2cbe29c460c99c74463` |
| Erhaltener Live-Blasebalg-Testentwurf | `a8a7402166e4414fd38df16066f70f1b04cd48c6` |
| Ergänzender nativer GitLab-Prüfjob | `10775837cfedf3bfa417eb239f04c5603d15fac9` |

Die gemeinsame Nachfolge integriert diese Inhalte und die anschließend tatsächlich
geprüften Korrekturen. Die historischen Entwurfsberichte bleiben ihrer damaligen
Revision zugeordnet. Der [Wiederaufnahme-Checkpoint](AETERNA_RESUME_20261130.md)
beschreibt den früheren Sicherungszeitpunkt.

## R4 im bestehenden Arbeitsplatzsystem

Katalog, beide Materialisierungswege, Original-Baker und APK-Herkunftsprüfung
verwenden die R4-Quelle. Alle neun wiederverwendbaren Ressourcen werden mit
Griffmarkern, Geometrie und gegebenenfalls Animationsspuren überprüft. Die
APK-Prüfung bindet auch kompilierte Importziele an ihre wirklichen Quellbytes;
ein korrekter zusätzlicher Roh-GLB kann ein beschädigtes aktives Importziel nicht
verdecken. Zielkonflikte werden vor dem ersten Schreibvorgang abgewiesen.

Die platzierte Fabrica zeigt den originalen Doppelblasebalg mit seinem originalen
AnimationPlayer und unverändertem Pumpclip. Nur der passende bisher statische
Sichtunterbaum wird ausgeblendet. Die ursprüngliche Geometrie bleibt Referenz der
bereits gebauten Kollision. Es gibt keine zusätzliche Bewegungs-, NPC-, Besitz-,
Produktions- oder Spielstandautorität. `set_active(enabled: bool) -> void` bindet
die Darstellung an die bestehende Aktivierung des regionalen Dorfes. Pause und
ausgeblendete Regionen stoppen ihre Darstellung.

### Neuer tatsächlicher nativer Nachweis

Ein vollständig frischer Prüfstand enthielt elf Original-GLBs, sechs unveränderte
Produktions-/Prüfskripte und das R4-Manifest. Die offizielle Engine
`4.7.2.stable.official.ed1daf0bf` wurde gegen die bestehenden Archivpins und danach
gegen ihre tatsächlichen installierten Bytes geprüft.

| Prüfung | Tatsächliches Ergebnis |
|---|---|
| Drei betroffene GDScript-Compilerprüfungen | Alle erfolgreich |
| Frischer Import der elf Originalressourcen | Bestanden |
| Originaler Arbeitsplatz-Baker | Bestanden |
| R4-Laufzeit, Platzierung und Kollision | 31 Kontrollen bestanden |
| Eingebauter originaler Live-Blasebalg | 571 Kontrollen bestanden |
| Fehler-/Warnungsprüfung der finalen nativen Logs | Keine Befunde |
| Erneute Prüfung aller 18 Eingänge und der Engine | Vollständige Bytes unverändert |

Die Griffe bleiben ohne messbare Anheftungsabweichung an ihren Originalgelenken;
die animierte Wurzel driftet nicht. Alle 67.267 ursprünglichen Fabrica-Dreiecke
bleiben in der Kollisionsreferenz. Die maximale gemessene Abweichung beträgt
0,000001907 m. Alle vier Qualitätsprofile wurden geprüft.

Der erste Live-Test wurde trotz intern bestandener Einzelkontrollen wegen echter
Exit-Fehler abgewiesen. Sein Negativfixture hatte die Besitzer sämtlicher
GLB-Unterknoten umgeschrieben. Der reparierte Test erhält die interne Szenenstruktur.
Zusätzlich wird ein nicht räumlicher instanziierter Root vor dem fehlschlagenden
Node3D-Cast korrekt mitsamt Unterbaum freigegeben. Der neue Negativfall und eine
Orphan-Prüfung bestätigen diesen Fehlerpfad. Die initialen Fehlerlogs bleiben
vollständig erhalten. [Native Originalbelege und Grenzen](evidence/r4_combined_20261130/native/README.md).

## Android-Validierung und Bauumgebung

Der vorherige GitLab-Kandidat auf `033c143c` erzeugte tatsächlich eine APK mit
1.133.420.220 Bytes, bestand aber die Abschlussprüfung nicht. Der Trace erreichte
während des umfangreichen Validatorberichts sein 4-MiB-Limit. Ein fehlender
XML-Decoder und ein von AAPT nicht ausgegebener Launcher ergeben im vorhandenen
Validator zwingend einen unvollständigen Nachweis; das beweist keinen fehlenden
Launcher in der APK. [Originalbeobachtung](evidence/r4_combined_20261130/prior-qa-job-observation.json).

Die Ergänzung installiert exakt gepinnte offizielle Android Command-line Tools
23.0 und verwendet den bereits vorhandenen XML-Prüfpfad unter dem gepinnten
JDK 17. Echte mit AAPT2 kompilierte Manifestfälle belegen den gültigen Startalias
und die weiterhin zurückgewiesenen ungültigen Varianten. Die vollständige
Werkzeug-Byteclosure muss auch nach der nativen Nutzung unverändert bleiben;
neu erzeugte SDK-Metadaten werden nicht ausgeblendet.

Der erste originale Decoderaufruf erzeugt `.knownPackages` und drei `package.xml`-
Dateien. Der Bootstrap führt diesen nativen Initialisierungsschritt deshalb mit
dem bytegeprüften gepinnten JDK vor Aufnahme der ersten SDK-Byteclosure aus.
Ein frischer Aufbau, die echten Manifestprüfungen und der anschließende vollständige
Readback bestätigen unveränderte 454 JDK- und 11.485 SDK-Dateien. SDK-only ohne
vorhandenen exakt geprüften JDK wird vor einem Download abgewiesen; engine-only
bleibt unabhängig. Es gibt keine Ignore-Ausnahme und keine nachträglich geänderte
Prüfsumme.

Jeder APK-Validierungsversuch erhält einen eigenen vollständigen redigierten Log
und, sofern vorhanden, den tatsächlichen JSON-Bericht außerhalb des temporären
Exportordners. Die Konsole zeigt nur eine begrenzte Zusammenfassung. Ein
fehlgeschlagener Versuch ersetzt weder eine frühere gültige APK noch deren
Prüfbelege. Die Paket-, Signatur-, Ressourcen- und Exportgates bleiben verbindlich.

Der Marcus-Adapter verwendet ausschließlich einen tatsächlich bytegebundenen
Blender 4.3.2 direkt. Bei einem erfolgreich verifizierten anderen numerischen
Blender-Release bleibt der ursprüngliche checksum-geprüfte Installer erhalten.
Damit bleibt der vorhandene GitLab-Host mit Blender 4.0.2 funktionsfähig. Ungültige
Receipts, veränderte Binärbytes, fehlgeschlagene Probes oder falsche Fähigkeiten
werden nicht als Fallback-Erfolg behandelt.

## Verpflichtende Tests des nächsten QA-Kandidaten

Die bisherigen 20 Funktionsgruppen werden um `fabrica_r4_runtime` und
`authored_workplace_bellows` erweitert. Der Export verlangt jetzt exakt 22
erfolgreiche Gruppen mit ihren tatsächlichen Logs. Ein alter 20-Gruppen-Bericht
oder ein PASS-Marker neben einem nativen Fehler reicht nicht aus. Die vorhandenen
CharacterCore-, Bewegungs-, Dialog-, Signatur- und Ressourcengates bleiben erhalten.

Der nachfolgend geplante Versionsstand ist `0.8.0-cloud-20261130.3`, Code `2026113003`.
Der vorherige, gezielt abgebrochene Versuch trug `.2` / `2026113002`.
Ein ausdrücklich angeforderter Prüfbau verwendet weiterhin ausschließlich
`at.heinz.imperathen.qa`. Die reguläre App und ihre Signatur werden nicht ersetzt.
Die Original-Releasepipeline und ihre Grenzen werden nicht abgeschwächt.

Die gemeinsame Python-Prüfung der Revision `43369f34` umfasste 345 Androidfälle und 117
Probe-/Controller-/Cloud-/GitLab-Fälle: **462 bestanden, keine übersprungenen Fälle**.
Darin wurden alle neun AAPT2-/apkanalyzer-Manifestfälle tatsächlich unter dem
gepinnten JDK ausgeführt. Die 18 erfassten Quellfingerprints sowie sämtliche
Werkzeugbytes und ihre Receipt-Hashes blieben während des Laufs unverändert.
Die 14 Architekturtests und die Aktualitätsprüfung des 280-Skripte-Inventars sind
ebenfalls bestanden. Diese Werkzeug-/Vertragsprüfungen sind keine APK- oder
Geräteabnahme. [Endgültiger Python-/Werkzeugnachweis](evidence/r4_combined_20261130/python-sdk-final-closure.json).

## Nachfolgende unabhängige Ausführung und belegter Exportfehler

Die gemeinsame GitHub-Revision `43369f34f3e4c8b9df267759aca92c94a2b4fffd`
mit Tree `b322c085102630dda34cf4e713e44d61308cae1e` wurde anschließend vom
GitLab-Steuercommit `bccf254ffe092d5293c7d36fb3f095894e067977` frisch ausgecheckt.
Alle sechs ergänzten Controllerdateien wurden vollständig zwischen beiden
Plattformen zurückgelesen. Das bestätigt diese Controllerinhalte, keine identische
Git-Commit-Provenienz des gesamten Repositorys.

Der ergänzende [native R4-Job 18487055142](https://gitlab.com/Ullmann27/Imperathen/-/jobs/18487055142)
bestand am 30. November 2026 um 12:17:41 UTC. Er führte den frischen Originalimport,
Baker, R4-Laufzeittest und Live-Blasebalg-Test aus. Die native Prüfarchiv-Metadaten
und der PASS-Trace wurden gelesen; das private Archiv selbst wurde nicht heruntergeladen.

Der gleichzeitig gestartete [QA-Job 18487055139](https://gitlab.com/Ullmann27/Imperathen/-/jobs/18487055139)
wurde bewusst abgebrochen. Ein zusätzlicher tatsächlicher Android-Datenexport
reproduzierte vor seinem Abschluss einen Fehler im APK-Herkunftsvergleich:
Bei identischen Rohquellen, `project.godot`, Exportpreset und Quellfingerprint
erzeugte ein frischer Import andere kompilierte Szenenbytes. Die bestehende
R4-Prüfung lehnte den echten Export beim Vergleich gegen den Cache der ursprünglichen
Arbeitskopie ab; gegen die tatsächlich exportierte Kopie bestand dieselbe Prüfung.
Der Export war ein Datenarchiv, keine Android-APK und keine Geräteabnahme.

Die Pipeline wurde deshalb am 30. November 2026 um 12:20 UTC gezielt gestoppt.
Die SIGTERM-Meldung des laufenden Retarget-Prozesses ist Folge dieses externen
Abbruchs. Sie ist kein nachgewiesener neuer Bewegungsfehler. Der zuvor bestandene
native Job bleibt erhalten. Die [vollständige externe Beobachtung](evidence/r4_export_source_20261130/preceding-independent-ci.json)
bindet die exakten Job- und Controllerzustände, gelesenen Tracezeilen und Grenzen.

### Konkrete Korrektur und erneute Android-Prüfung

Der Builder übergibt dem unveränderten Paketvalidator jetzt die tatsächliche
Exportkopie als `--source-root`. Die Kopie wird zuerst gegen die genehmigte
Originalquelle geprüft und dann für das zugelassene QA-Paket konfiguriert. Ihr
bestehender vollständiger Quellfingerprint wird nach dieser Konfiguration erfasst,
nach dem nativen Import/Export erneut geprüft und unmittelbar vor Übernahme der
APK noch einmal verglichen. `.uid` und `.import` bleiben dabei erfasst; keine
bestehende Ausnahme wurde erweitert. Originalquelle, Version, Signatur, Dialog-
und Abnahmebelege werden weiterhin mit den bisherigen Gates geprüft.

Die geänderten Builder-/Diagnostikfälle prüfen den tatsächlich übergebenen
Import-, Export- und Validatorpfad. Vier veränderte Rohquelltypen müssen vor
Validierung scheitern; eine weitere Änderung nach erfolgreicher synthetischer
Validierung muss unmittelbar vor Übernahme scheitern. Eine vorhandene APK samt
Belegen bleibt in sämtlichen Fehlerfällen unverändert.

Die nachfolgende [Android-Prüfung](evidence/r4_export_source_20261130/android-regressions-final.json)
bestand **348 Fälle, keine übersprungenen Fälle**, darunter alle neun tatsächlichen
SDK-Manifestfälle. Ein zusätzlicher [nativer Exportnachweis](evidence/r4_export_source_20261130/native-export/final/equal-settings-export-proof.json)
und seine [sechs Kontrollen](evidence/r4_export_source_20261130/native-export/final/actual-export-negative-controls.json)
verwenden tatsächlich von Godot exportierte Daten. Die vier absichtlich beschädigten
Varianten werden abgewiesen; unveränderte und anschließend wiederhergestellte
Exportbytes bestehen. Der produktive Ressourcenvalidator ist unverändert.

Die 338 vom vorhandenen Fingerprint erfassten Dateien des gleich konfigurierten
nativen Prüfstands blieben über Import und Datenexport vollständig unverändert.
Das bestätigt den begrenzten Prüfstand; der folgende vollständige QA-Bau muss
dieselben Grenzen am gesamten Produkt selbst erfüllen. Der [unabhängige Review](evidence/r4_export_source_20261130/independent-review.json)
bindet die beiden finalen Quelldateien und trennt statische Prüfung, synthetische
Steuerflussfälle und tatsächliche native Exportbytes ausdrücklich.

## Getrennte Reviewperspektiven und Freigabegrenzen

1. **Godot Architect, simulierte Perspektive:** Die vorhandene Arbeitsplatzprojektion
   bleibt zuständig. Genau ein originaler AnimationPlayer steuert die neue sichtbare
   Baugruppe; keine neue Save- oder NPC-Autorität. Der deterministische Architekturindex
   erfasst weiterhin 280 Runtime-Skripte und die zusätzliche öffentliche Aktivierung.
2. **Bug-Hunter/QA, simulierte Perspektive:** Beschädigte Importziele, Zielpfadkonflikte,
   fehlerhafte Launcher, manipulierte Toolreceipts, unvollständige Funktionsberichte
   und der tatsächlich reproduzierte Objekt-Leak bleiben echte Fehlerbedingungen.
   Synthetische Kontrollen und native Engine-/Android-Werkzeugtests sind getrennt belegt.
3. **Lead Integrator, simulierte Perspektive:** Der gemeinsame Quellbaum wird mit den
   erhaltenen Teilständen verglichen; neue Belege binden die tatsächlich geprüften
   Dateibytes. Die frühere fehlgeschlagene QA und ursprüngliche Fehlerlogs werden
   nicht nachträglich als erfolgreich umetikettiert.

Diese Perspektiven ergänzen die tatsächlichen unabhängigen Agentenprüfungen und
ersetzen keine Ausführung. Der ergänzende GitLab-R4-Job prüft eine frische, exakt
gebundene GitHub-Quelle. GitLab-Steuercommit und GitHub-Produktcommit bleiben
getrennt. Fehlende native Commitübertragung auf GitLab und GitHub-Runnerprobleme
werden dadurch nicht zu einer Dual-Plattform-Freigabe.

Der aktuelle Nachweis ist keine vollständige Welt-, Rendering-, Motion-, Android-
Geräte- oder Nullstandabnahme. Der frühere strenge Motion-Lauf meldete 531 offene
Mess-/Abdeckungsbefunde. Ein neuer APK-Download gilt erst nach vollständiger
Paketprüfung, Speicherung und tatsächlichem Byte-Readback als verfügbar. Keine
Änderung an Main, Kontenrechten, Tarifen, Produktionsschlüsseln oder Alt-APKs.
