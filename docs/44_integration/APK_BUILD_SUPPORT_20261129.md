# APK-Bauhilfe für den gemeinsamen Nullstand – 29.11.2026

## Auftrag und Quellstand

Heinz hat diesen Support-Chat ausdrücklich beauftragt, dem vorherigen Chat bei Implementierung und APK-Bau zu helfen. Die aktive Runtime-/Motion-Arbeit bleibt beim bisherigen Integrator. Dieser zusammenhängende Supportabschnitt verbindet den vollständigen Android-Bau mit dessen neuen Gebäuden und vier erfolgreich wiederhergestellten Sprachaufnahmen.

- Supportzweig: `fix/nullstand-apk-build-20261129`.
- Gemeinsame veröffentlichte Basis: `e5e1ae6b356655cd76c1e8cfd09aa74cb9b923eb`.
- Basisbaum: `ecab54eea7f85375151f0c7b964b6e78c236c1b5`.
- Der lokale Ausgangscommit `162b67d8efabc6ebe4b7b6fd14ca2067d6bbb83e` hat exakt denselben vollständigen Dateibaum. Die abweichende Commit-Metadatenidentität wird nicht mit einem anderen Codebestand verwechselt.
- Ziel ist `integration/nullstand-four-chats-20261129`; kein Merge nach `main`.

## Implementierte Anschlüsse

Der vorhandene vollständige Workflow `fold7-city-apk.yml` reagiert nun auch auf den gemeinsamen Nullstand- und den Supportzweig. Sein Pflicht-Preflight verlangt die versionierte Workplace-Runtime, deren Builder, den vorhandenen Regressionseintrag und den Export des Baumanifests. Ein noch unvollständig integrierter Quellstand wird ausdrücklich gestoppt.

In APK- und Bildprüfjob werden die exakten veröffentlichten Taberna-/Fabrica-Originale bereitgestellt. Vorhandene abweichende Dateien werden nicht ersetzt. Die bekannte Produktionsquelle ist über Archiv-ID, Größe und SHA-256 gebunden. Es folgen der bestehende Godot-Bake, Prüfung der tatsächlichen Szenen-/Kollisionshashes, Routenaufbereitung und die vorhandene Begehungsprüfung mit zwingender Originaljugend. Erst danach entstehen die Quellfingerprints für die bestehenden Gesamttests.

Die vier Sprachdateien stammen ausschließlich aus dem vollständig erfolgreichen Lauf [46300809848](https://github.com/Ullmann27/Imperathen/actions/runs/46300809848). Ein neuer Helfer prüft zusätzlich Live-Metadaten, Workflow, Branch, Quellrevision, exakte Artefakt-IDs/-größen/-hashes, erfolgreiche Runtime-Belege, unveränderte Produktionsskripte und die Audio-/Viseme-Prüfsummen. Die endgültige Onset-Korrektur ist Teil dieses Vertrags. Die Zielidentitäten kommen aus der bestehenden Produktionsdefinition `recheck_recovery_asr.TARGETS`.

| Eingabe | Artefakt-ID | Bytes | SHA-256 |
| --- | ---: | ---: | --- |
| Vier Kandidaten | 15325967585 | 282104 | `c3d146de545a939e7b670b951762ebf8f2ae97d644b5746c9c32886c433c0006` |
| Technische Runtimebelege | 15325699676 | 30111 | `8669f7bc6c8fd33170f273fd571ba280449c5869cc63e1a8b6e57013c0c7a7a7` |

Danach laufen die bestehenden Onset-, vollständigen Coverage-, Lipsync-, Engine-, Motion-, Originalfiguren-, Paket- und Signaturgates unverändert weiter.

## Geschlossene Lücken der APK-Inhaltsprüfung

`validate_android_apk.py` prüft nun die gesamte neue Workplace-Familie: beide Originalmodelle, beide Szenen, beide Kollisionen, Katalog/Manager, Farbadapter, Baumanifest und Valdora-Routenraster. Die Aktivierung erkennt auch eine vollständig im Paket vergessene Familie anhand ihrer aktuellen Quelldateien. Historische Stände werden nicht allein wegen gemeinsam genutzter älterer Dateien aktiviert.

Das Baumanifest muss beide eindeutigen Gebäude mit bestandenen Baubelegen enthalten. Rohe JSON-Dateien stimmen bytegenau mit den bereitgestellten Quellen überein; Original-, Szenen- und Kollisionshashes werden gegen die tatsächlichen Quellen beziehungsweise direkte Paketbytes geprüft. Transformierte Godot-Payloads werden aufgelöst und separat gehasht. PCK-Inhalte ohne unterstützte Inhaltsprüfung bleiben unvollständig.

Die neue CC0-Materialbank hat einen eigenen Paketvertrag mit Bibliothek, Katalog und allen zwölf Texturen der drei Familien. Fehlende Relief-, Normal-, ORM- oder Albedotexturen verhindern den statischen Erfolg.

Der Bauaufruf übergibt außerdem `--authored-dialogue artifacts/voice/authored.json`. Der Validator vergleicht sämtliche vom tatsächlich geprüften Runtimecode exportierten Sollzeilen mit dem APK-Sprachkatalog. Eine fehlende komplette Aufnahme kann nicht durch einen intern konsistenten verkürzten Katalog verborgen werden. Die vorhandene Aliasauflösung nach Sprecher und exaktem Text bleibt gültig. Der Bauhelfer sichert eine temporäre Kopie des Dialogexports und verlangt dessen passenden Hash im Validierungsbericht; Änderungen während des Exports blockieren die Übernahme der APK.

## Tatsächliche Prüfung

| Prüfung | Ergebnis |
| --- | --- |
| Vollständige Python-Android-Regressionsauswahl | 287 Tests bestanden |
| Architekturindex | 14 Tests bestanden, 278 Runtime-Skripte, aktuell |
| Workflow-Parsing und Shellsyntax | YAML gültig, alle 35 Shellblöcke `bash -n` bestanden |
| Originale vier Sprachdateien mit vorhandenem ffmpeg/ffprobe-Staging | vier eingespielt, keine fehlend; 171 vorhandene Zeilen unverändert, zusammen 175 |
| Wiederholung bei bereits vorhandenen Aufnahmen | vier korrekt übersprungen, keine Ersetzung |
| Unabhängiger Review Bauhelfer/Validator/Workflow | kein verbleibender konkreter Integrationsfehler im geprüften Umfang |
| Diffkontrolle | bestanden |

Die ersten breiten Tests im absichtlich schmalen Supportcheckout fehlten an nicht ausgecheckten, bereits versionierten JSON-Eingaben. Diese wurden unverändert aus genau dessen HEAD bereitgestellt; anschließend bestand die vollständige Auswahl. Kein Test und keine Qualitätsgrenze wurde abgeschwächt. [Maschinenlesbarer Nachweis](evidence/apk_support_20261129/validation.json), [vollständiges Python-Testlog](evidence/apk_support_20261129/android-tests.log).

Die ZIP-Negativkontrollen sind ausdrücklich synthetische Testdaten. Ihr erfolgreicher Inhaltstest ist keine echte APK-Abnahme; die entsprechenden Android-Kernprüfungen bleiben bei diesen Fixtures absichtlich fehlgeschlagen.

## Drei getrennte Rollenprüfungen

1. **Godot Architect:** vorhandene Runtime-, Bau- und Exportautoritäten angebunden. Keine neue Gameplayklasse, kein neuer Weltzustand, keine Änderung an der Figuren-/Save-Autorität. Nodeverträge bleiben beim laufenden Workplace-Integrator.
2. **Bug-Hunter / QA:** fehlende Gesamtfamilien, fehlende Importziele, veraltete Routen/Baubelege, unvollständige Sprachidentitäten, Archiv-/Hashabweichungen und Änderungen während des Exports durch reproduzierbare Gegenfälle geprüft.
3. **Lead Integrator:** exakte Quellbasis, unabhängiger Review, vollständige lokale Python-Prüfung und konfliktgeprüfte Übergabe an den gemeinsamen Arbeitsbaum. Diese Rollenbeschreibung ersetzt keinen Engine- oder Gerätelauf.

## Verbleibende Gesamtfreigabe

Ein neuer vollständiger APK-Bau wurde mit diesem isolierten Werkzeugabschnitt noch nicht bestanden. Der vorherige Integrator muss seine laufenden Workplace-/NPC-/Motionänderungen auf derselben Revision abschließen und sichern. Danach startet der nun angeschlossene vollständige Workflow. Nicht bestandene Motion-, Figuren-, Sprach- oder andere bestehende Gates verhindern weiterhin den Export. Signierschlüssel, Paketisolation und Schutz vorhandener Installationen bleiben erhalten.

Die vier archivierten Stimmen haben technische Runtimebelege; Hörabnahme und physische Geräteabnahme bleiben ausdrücklich offen. Aus dem Supportabschnitt folgen keine neuen Aussagen zu Fold7-FPS, Wärme, Installation, grafischer Endabnahme oder einer fertigen Stand-Null-APK.
