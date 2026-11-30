# Marcus: vorhandenes Blender beim lokalen Bau überprüft wiederverwenden

Basis: `033c143c7049b450bca1e0bc9fd2b57e933f9353`. Dieser enge
Infrastrukturfix verändert weder Modelle, CharacterCore noch Export- und
Produktprüfungen. Die vollständigen Originalbelege stehen unter
`evidence/marcus_host_reuse_20261130/`.

## Reproduzierter Abbruch

Der vorherige lokale QA-Bau bestand die Produktionsschritte bis einschließlich
Godot-/Android-Werkzeuge, stoppte aber im folgenden Marcus-Schritt vor dessen
Export. `install_marcus_blender.sh` versuchte Blender 4.3.2 erneut herunterzuladen;
beide ursprünglichen Requests endeten mit HTTP 403. Die gesonderte spätere
Endpunktprobe beobachtete HTTP 503 beziehungsweise 403. Der eingefrorene
033c143c-Fehllauf bleibt unverändert ein fehlgeschlagener Lauf ohne APK.

Der Host hatte Blender 4.3.2 bereits installiert. `/usr/bin/blender` besitzt
94.967.000 Bytes und SHA-256
`0dfe9af0f3e67643ecf15327fa5e14e7315f61d1a81afdcafe76a71b1918e2b4`.
Dieser Eingang ist im bestehenden IMPERATHEN-Toolchainbeleg gebunden. Seine
Verwendung wird ausdrücklich als Hostinstallation dokumentiert; sie behauptet
keinen erfolgreichen Download oder Bytevergleich eines offiziellen Blenderarchivs.

## Enge Übersetzung der Infrastruktur

`tools/ci/cloud_workflow.py` akzeptiert ausschließlich die beiden bereits
bekannten SHA-256 des vollständigen Marcus-Schrittes: Build/QA und Visual.
Zusätzlich bleibt das unveränderte Installerskript selbst an seinen SHA-256
gebunden. Ein geänderter Installer oder Produktbefehl verlangt erneut eine
bewusste Prüfung und wird zurückgewiesen.

Die Übersetzung ist nur mit einem zuvor vollständig geprüften Toolchainbeleg
aktiv. Sie liest den Beleg erneut, prüft dessen Hash und den tatsächlichen
Blenderpfad samt Binaryhash. `--version` muss exakt Blender 4.3.2 melden. Ein
separater echter Blenderprozess prüft `bpy.app.version`, eine NumPy-Berechnung
und den registrierten glTF-Exporter. Fehlende, widersprüchliche oder mehrfache
Probeausgaben blockieren den Schritt.

Danach legt der ausführbare Schritt im privaten temporären Jobverzeichnis einen
neuen Ordner und einen Symlink auf das geprüfte Binary an. Beide Befehle schlagen
bei einem bereits vorhandenen Ziel fehl; vorhandene Dateien werden nicht
überschrieben. Die vollständigen ursprünglichen Befehle für `build_marcus.py`,
`validate_hero.py`, alle vier Qualitätsstufen, Berichtspfade und
`IMPERATHEN_REQUIRE_MARCUS=1` bleiben anschließend wortgleich erhalten.

Release-/QA-Workflowdateien, Originalinstaller, Modellgeneratoren und statische
Assetprüfung sind bytegleich zur Basis. Signaturtrennung, Quellenbindung,
Framebuffer- und Motion-Gates bleiben erhalten. Ohne Toolchainbeleg verwendet
der Adapter weiterhin das Originalrezept.

## Tatsächlich ausgeführte Prüfungen

Die neue Wiederverwendungsregression scheiterte zuerst gegen den alten Adapter:
der vorhandene bytegebundene Blender wurde nicht erkannt. Danach bestanden
**33/33 Cloudadaptertests**, darunter acht neue Testmethoden mit Unterfällen für
beide Schrittvarianten, veränderte Produktbefehle, abweichenden Installer,
fehlenden/veränderten Beleg, falsche Binarybytes oder Pfade, falsche Versionen,
fehlende native Fähigkeiten und ein schon belegtes temporäres Ziel.

Der Architekturindex wurde regeneriert, mit allen 14 Generatorregressionen
geprüft und anschließend als aktuell bestätigt. Er bleibt bei 280
Runtime-Skripten unverändert. Dies ist keine neue Godot-Spielprüfung.

## Echter nativer Marcus-Schritt

Die vorhandene vollständige Toolchain wurde erneut über 11.808 deklarierte
Dateien gelesen. Der echte Probe bestätigte Blender 4.3.2, NumPy 2.2.4 und
`EXPORT_SCENE_OT_gltf`.

Anschließend lief das tatsächlich übersetzte Original-Shellskript in einer
eigenen isolierten Kopie der acht benötigten Eingänge. Die Original-Blenddatei
wurde vor dem Kopieren zusätzlich gegen Gitblob
`488d2b72ec717f7f896e9edcf4790785308aab88` geprüft. Der eingefrorene vorherige
QA-Checkout wurde ausschließlich gelesen. Alle acht Eingänge waren nach dem
neuen Lauf unverändert.

Der vollständige Marcus-Schritt endete nach **27,03 Sekunden mit Exitcode 0**.
Er erzeugte vier tatsächliche GLBs, die der unveränderte statische Validator
danach vollständig las und akzeptierte:

| Qualitätsstufe | Dreiecke | Statische Prüfung |
|---|---:|---|
| 0 | 32.820 | Bestanden |
| 1 | 16.465 | Bestanden |
| 2 | 7.297 | Bestanden |
| 3 | 2.908 | Bestanden |

Dateigrößen und SHA-256 der erzeugten Dateien stehen in `receipt.json`.
Der originale Exportlog erhält die Warnungen über mehrere Bildnodes pro
Textursampler. Original-Log und ausgeführtes Shellskript liegen verlustfrei als
UTF-8-Feld `text` mit Bytezahl und Hash in `.json`-Containern; keine Ausgabe wurde
zu einem fiktiven glatten Lauf umgeschrieben. Die Ressourcenüberwachung griff
nicht ein. Beleg und Blenderbinary waren danach unverändert.

## Prüfperspektiven und Grenze

1. Architektur: ausschließlich vorhandene Infrastruktur wiederverwendet;
   keine Spielautorität, Node, Szene oder öffentliche Runtime-Schnittstelle geändert.
2. Fehlerprüfung: ursprüngliche Lücke zuerst nachgewiesen, anschließend
   Ablehnungsfälle sowie tatsächlichen nativen Export und Validator ausgeführt.
3. Integration: Quellenbytevergleich, unveränderter Index und Originalnachweise
   erhalten; zusätzlicher unabhängiger Lead-Diffreview bestätigte die enge
   Übersetzung vor dem nativen Lauf.

Die drei Perspektiven sind kein Ersatz für die nicht ausgeführten späteren
Pflichtprüfungen. Der erfolgreiche Einzelabschnitt ist keine vollständige
Android-Produktion. Godot-Import, Bewegung, Sichtabnahme, Geräteprüfung und
APK-Export wurden hier nicht ausgeführt. Die separate bekannte lokale
Framebuffer-Sperre bleibt offen. Es wurde keine neue APK angeboten, kein
Remotejob gestartet und keine Änderung nach `main` übernommen.
