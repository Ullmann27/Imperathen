# AETERNA – tatsächlicher Produktions- und Integrationsstand

Stand: 29. November 2026. Arbeitsbranch: `feature/aeterna-production-foundation-20261129`.

Dieser Abschnitt stellt die vorhandenen Produktionsquellen wieder her, schließt konkrete Lücken der Asset-Pipeline und prüft vollständige Gebäudekandidaten früh in Godot. Er ist keine fertige Gesamtspiel- oder Android-Abnahme. Die vier Drehbuchbände und die vorhandene platzierte Welt bleiben erhalten.

## Ausgangsrevision und vorhandene Architektur

GitHub wurde tatsächlich erneut gelesen. Die bestätigten Heads sind:

| Linie | Commit | Behandlung |
| --- | --- | --- |
| PR #218 / `integration/aeterna-final-20261128` | `fec7bcbdb46213b1b0ab4b9e6e10edb353891441` | Vorhandene Integrationsgrundlage |
| PR #219 / `feature/valdora-taberna01-asset-pipeline-20261129` | `f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01` | Tatsächliche Basis dieses Branches |
| `fix/aeterna-final-youth-ground-contact-20261129` | `40d2aa957de4412f7c049a0ff0f5af47fe688542` | Separater Fix; kein Vorfahr der Basis, hier nicht integriert |
| `fix/aeterna-final-market-replenishment-20261129` | `0e84f727147a944a996f19988235cd796c912297` | Separater Fix; kein Vorfahr der Basis, hier nicht integriert |

Die Basis enthält weiterhin **5.188 versionierte Dateien und 276 GDScript-Dateien unter `prototype/scripts/`**. Die erneute Zählung bestätigt somit die zuvor historischen Zahlen. [Die maschinenlesbare Inventur](evidence/aeterna_20261129/repository_inventory.json) enthält Git-Blob-IDs und vorhandene Pfade der angeforderten Quelltypen. Ein sparsamer Textcheckout ist kein Befund fehlender Binärdateien im Repository. Tatsächlich eingelesene GLBs werden einzeln benannt; es gibt keine erfundene Vollprüfung jedes historischen Binärassets.

WorldModel, CharacterCore, EquipmentComponent, CombatActions, MeleeCore, CombatFormula und RenderProfile erhalten ihre vorhandenen Zuständigkeiten. Es entsteht kein neuer Autoload. Der bestehende Runtime-Index wird mit `tools/architecture/build_index.mjs` regeneriert und geprüft; neue Testskripte gehören gemäß bestehendem Indexvertrag nicht zu dessen Runtime-Liste.

Die vorgesehenen Namen `combat_progression.gd`, `input_buffer.gd`, `motion_warper.gd`, `human_micro_life.gd`, `smart_object_interaction.gd`, `paired_finisher_controller.gd` und `ballistics_and_hitzones.gd` existieren an der Basis nicht. Die zugehörigen Funktionen sind jedoch teilweise bereits vorhanden: ChapterAbilities, CombatActions.available, reale Melee-Sweeps, Poise, Reaktionen, die 0,20-s-Parade, Hitstop, MeleeRanged, zonenabhängige CombatFormula sowie FacialMotion. Deshalb wurde keine zweite Schadens-, Besitz-, Progressions- oder Animationsautorität angelegt.

## Wiederhergestellte und kontrollierte Quellen

### Google Drive und Meshy

Die Sicherung enthält 448 Dateien: 444 Archivteile und vier Metadateien. Alle acht Teilfolgen sind im Verzeichnisbestand vollständig. Der Manifestbestand unterscheidet 101 Aufträge von **99 tatsächlich heruntergeladenen Modellen**: 13 Image-to-3D und 58 Text-to-3D für IMPERATHEN sowie 28 Modelle eines anderen Projekts. Verzeichnisvollständigkeit bestätigt noch nicht die Bytes sämtlicher Archive.

Für den tatsächlich benötigten Text-to-3D-Teil 3 von 3 wurden **25 Teile vollständig geladen, geordnet rekonstruiert und per SHA-256 geprüft**. Die kombinierte ZIP-Prüfsumme, ZIP-CRC und alle 34 Modellprüfsummen stimmen. ZIP-SHA-256: `15ed228874abe8648f38b09281841cc17a4ab8d425829eee149c6bb690886676`.

Die 34 wiederhergestellten Rohmodelle enthalten keine Skins, Animationen oder nutzbaren Griffmarker; zehn enthalten Texturbilder. Ihre Dreieckszahlen liegen zwischen 1.390 und 29.531. Viele historische Quellen wurden für etwa 100 n. Chr. bezeichnet; sie erhalten keine automatische Freigabe für die Startwelt 58 v. Chr. Insbesondere eine Pompeji-Gladius-Bezeichnung wird nicht als ausreichender Nachweis für die spätrepublikanische Kampagne behandelt.

Das neue Werkzeug `tools/art/restore_meshy_backup.py` führt diese Wiederherstellung reproduzierbar durch. Es verwendet die vorhandene Projektfilterung, prüft auch die Bytes ausgeschlossener Archivmitglieder, lehnt Pfadtraversierung und Symlinks ab, überschreibt keine Quellen und veröffentlicht sein Abschlussmanifest erst nach erfolgreicher Prüfung. Die tatsächliche Ausführung des neuen Werkzeugs stellte dieselben 34 Modelle erneut kontrolliert bereit. **29 Regressionen bestanden.** Private Jugendmodelle, fremde Projekte, vollständige private Quellmanifeste und signierte Downloadlinks werden nicht öffentlich übernommen.

Das Figurenatelier-ZIP wurde ebenfalls tatsächlich gelesen: CRC und zehn Dateiprüfsummen bestanden. Das ältere QA-Video vom 25.11.2026 wurde anhand von sieben Bildern geprüft. Seine Befunde betreffen ausschließlich diesen alten Bildstand; daraus werden keine aktuellen FPS oder aktuellen Qualitätswerte abgeleitet. [Sanitisierter Wiederherstellungsbeleg](evidence/aeterna_20261129/backup_inventory_summary.json).

### Higgsfield / Blender

| Atelier | Tatsächlich gelesene Revision | Messbarer Inhalt |
| --- | --- | --- |
| Valdora Props | 7 | 16 Meshes, 15.124 Basisdreiecke |
| Taberna 01 | 2 | 116 Meshes, 75.818 Basisdreiecke, 18 Materialien, 54 gepackte Bilder |
| Brutus | 1 | 72 Meshes, 81.430 Basisdreiecke, 14 Materialien; keine Armature, Actions, Shape Keys oder Texturbilder |

Brutus ist damit eine statische Studie. Ein vorhandenes Produktionsrig wurde dort nicht nachgewiesen. Die ursprünglichen Props- und Taberna-Blenderdateien wurden unverändert heruntergeladen, gehasht und separat gesichert. Die gehosteten Projektstände wurden nicht überschrieben oder als neue Revision ausgegeben. [Inventurbeleg](evidence/aeterna_20261129/higgsfield_inventory_summary.json).

## Fertige technische Produktionsgrundlagen

### Kontrolliertes Cleanup

`cleanup_imperial_asset.py` isoliert ausdrücklich ausgewählte Familien in neuen Produktionsdateien. Es prüft Maßstab, Transformationen, kontrollierte Topologieoptionen, kleine Mesh-Inseln, UVs, Normalen/Tangenten, Materialien, Texturen und tatsächlichen GLB-Export. Boden- und Griffpivots sind getrennt; Weltgeometrie und Marker dürfen durch einen reinen Pivotwechsel nicht wandern. Statische LODs benötigen explizite meshbezogene Reduktions- und gemessene Oberflächenfehlergrenzen.

Ein realer Befund zeigte, dass Blender-Bibliotheken über Shader-Objektzeiger, Custom Properties oder Editor-Bone-Shapes ungewollte Objekt-Datablocks einschließen können. Die Pipeline prüft deshalb den tatsächlichen ID-Verweisgraphen und die gesamte Objektmenge nach dem Reload. Nicht ausgewählte Mesh-Vorfahren werden blockiert. Generierte und bereits gepackte Bilder werden entsprechend dem tatsächlichen Blender-Verhalten unterschiedlich behandelt. Der vollständige Vertrag und aktuelle Prüfzahlen stehen in [ASSET_CLEANUP_CONTRACT.md](ASSET_CLEANUP_CONTRACT.md).

**Die ursprüngliche positive Erwachsenenfigur-Roundtrip-Prüfung genügte nicht für Skinning-Erhaltung.** Der anschließende Integratorbefund wurde tatsächlich reproduziert: Der Blender-Exporter reduzierte fünf Gewichte von je 0,2 auf vier von je 0,25; außerdem entfernte er positive Einflüsse bis einschließlich 0,0001. Die Tunika der realen Erwachsenenfigur enthält einen solchen kleinen Einfluss. Dieser Cleanup-Kandidat wird daher zurückgezogen und vor der Ausgabe gesperrt. Seine Original-GLB bleibt unverändert. Die frühere Datei ist kein freigegebenes Charakterergebnis. Finger-, Twist-, Deformations- und Materialarbeit bleibt erforderlich.

### Texturwerkstatt und echter Cycles-Baker

`prepare_pbr.py` übernimmt vorhandene Tangent-Normals, konvertiert DirectX-Grün ausdrücklich und verwendet einen gemeinsam geprüften ORM-Packer. `bake_pbr.py` projiziert echte High-/Low-Geometrie mit Cycles CPU. Es erzeugt Albedo, Normal, AO, Roughness, Metallic, ORM, eine isolierte Blender-Datei und ein selbständiges GLB. Die Albedo enthält keine multiplizierte AO.

Ein Low-only-Abdeckungspass und ein High-to-Low-Pass müssen exakt dieselben Zieltexel erreichen. Eine zusätzliche dreiecksweise Prüfung verhindert falsche Erfolge bei nicht gerasterten UV-Inseln. Nicht unterstützte Materialeigenschaften werden ausdrücklich abgewiesen. Effektive OBJECT-Materialslots werden auf der temporären Kopie korrekt normalisiert; der gewählte UV-Atlas und vorhandene Marker werden im tatsächlichen Export nachgeprüft.

**27 Python-Tests und acht echte Blender/Cycles-Regressionen bestehen.** Der positive analytische Test erreicht 13.456 Zieltexel ohne Projektionslücke. Ein unabhängiger Wiederholungslauf der vorherigen Fehlerproben bestätigt die Reparaturen. Der endgültige Baker-Testexport besteht außerdem **13 tatsächliche Godot-Import-/PBR-Prüfungen**. Die Testfläche ist kein neues historisches Produktionsasset. [Werkstattvertrag und reproduzierbare Aufrufe](../../tools/art/asset_materials/README.md), [Cycles-Beleg](evidence/aeterna_20261129/cycles_regression.json), [Godot-Beleg](evidence/aeterna_20261129/cycles_godot_summary.json).

### Zehn vollständige Produktionsprompts

[PRIORITY_ASSET_PROMPTS.md](PRIORITY_ASSET_PROMPTS.md) und `tools/art/priority_asset_prompts.json` enthalten die zehn angeforderten Familien mit jeweils vollständigem Global Style Lock, funktionalem Bedarf, tatsächlichen Wiederverwendungspfaden und Freigabegrenzen. 39 vorgeschlagene IDs sind als Produktionsbedarf gekennzeichnet. Die Prompts sind keine angeblich erzeugten Modelle; es wurde keine kostenpflichtige Generierung gestartet.

## Taberna 01 – tatsächliche Ursachenbehebung und Engine-Test

Der vorhandene Generator wurde unter Blender 4.3.2 reproduzierbar ausführbar gemacht. Die Ausgabe erhält **116 Baugruppen, 75.818 Dreiecke, 18 Materialien, 54 eingebettete Texturbilder und 146 GLB-Material-Primitives**.

Die bisherigen 45 geometrischen Strahlen übersahen einen realen Durchgangsfehler: Die echte CharacterCore-Kapsel blieb an der hinteren Küchentür an der Kochstelle hängen. Die Ursache wurde durch Verschieben der vollständigen Kochstellengruppe um 65 cm nach innen behoben. Keine Kollision wurde entfernt. Der identische Test scheitert am alten Modell und besteht am korrigierten. Anschließend wurden ein 81-mm-Sockelspalt durch Verlängern ausschließlich der untersten vorhandenen Steine und schwebende Möbelgruppen durch eine zusammenhängende Bodenkorrektur behoben.

Die endgültige GLB besteht **605 von 605 Prüfungen** unter der tatsächlich installierten `4.7.2.stable.official.ed1daf0bf`: echter Import, PBR-Kanäle, 116 konkave Mesh-Kollisionen, fünf CharacterCore-Laufwege und eine Wand als Negativkontrolle. Die Charakterkapsel ist 1,78 m hoch und hat 0,29 m Radius. Die simulierte Testdauer ist kein Performance-Benchmark.

Endgültige Prüfsummen:

- GLB: `7eeaf093535b5b2bd783a4f50f849af3fab1328ec9b2e755aaad451d8b360376`
- Blender-Datei: `2c7b266a0bd7c9a6c97892914e1b6375462881d5aca31d63c522c5054890de1f`

Beide Dateien wurden nach dem Hochladen erneut vollständig heruntergeladen und per SHA-256 verglichen. Fünf neutrale Cycles-Ansichten und ein zusätzlicher rückseitiger Innenraum-Cutaway zeigen Hülle, Gaststube, Küche und beide Schlafräume. Der Zusatzrender verändert die gehashte Blender-Datei nicht.

**Visuelle Endabnahme bleibt offen:** Dach-/Bodenwiederholungen, Möbelkanten, individuelle Nutzungsspuren und stärkere Differenzierung der Gästezimmer benötigen weitere Veredelung. Die technische Freigabe erfindet keinen AAA-Qualitätsnachweis. [Alter Fehlerbeleg](evidence/aeterna_20261129/taberna_before_fix_failures.json), [Endgültiger Godot-Beleg](evidence/aeterna_20261129/taberna_godot_summary.json), [Innenraum-Renderbeleg](evidence/aeterna_20261129/taberna_interior_render_receipt.json).

## Tatsächliche Prüfrollen

### Neue Fabrica 01 – Produktionsrevision 1

Die eigenständige 8, 8 × 8,4 Meter große Schmiede besitzt zwei echte Durchgänge, acht Fensteröffnungen, ein getrenntes Ziegeldach mit Rauchöffnung, heiße und kalte Arbeitszonen, Esse, Amboss, Kohle, Werkbank, Wasserbecken, Regal, Rohlinge, Brennholz und Beleuchtung. Vorhandene Familien-/Schmiede-Geometrie und die geprüften Taberna-Materialhelfer wurden gezielt weiterverwendet. Die bestehende Nerva-Schmiede wurde nicht überschrieben.

Acht Werkzeuge liegen als eigene GLBs vor: Kreuzschlaghammer, Holzhammer, lange Zange, Meißel, Runddorn, Feile, Schürhaken und Arbeitsmesser. Jeder Export enthält echte `SOCKET_RIGHT_HAND`, `SOCKET_HIP` und `Handle_Grip`-Rahmen; Hand und Griff stimmen am lokalen Ursprung überein. Der Doppelblasebalg wird zusätzlich separat mit einem kombinierten Clip aus zwei Gelenkrotationen und zwei Morph-Kanälen ausgegeben. Diese Marker und Clips erfinden noch keine autoritative NPC-Arbeitstransaktion.

Der geprüfte lokale Lauf r3, Berichtrevision 1, enthält 52.629 Dreiecke, 73 Meshes, 103 Materialflächen und 15 Materialien. 24 Blender-Prüfungen und acht Ausgabeprüfungen bestehen. Derselbe Engine-Runner bestätigt 426/426 Prüfungen, sechs Kapselwege mit zehn Wegabschnitten und einen echten Wand-Negativtest. GLB-SHA256: `77d46dcab33b824e1a9b683a8d805c96e568e21dfb896c279d2b732ef6f0a1b0`.

Die Sichtprüfung entdeckte überlagerte Bodenflächen; Fundament/Mörtelbett wurden an ihrer Ursache korrigiert und erneut geprüft. Sechs echte neutrale Ansichten sind vorhanden. Der Integrator hat zusätzlich konkrete visuelle Veredelung angeordnet: Ruß-/Hitzealterung, lokal plausible Asche, Werkbankgebrauchsspuren und kleine Arbeitsstücke. Diese nächste Produktionsrevision wird separat belegt; r3 bleibt unverändert. Historische Detailfreigabe, LOD, eigentliche Welt-/Smart-Object-Anbindung und Android bleiben offen.

### Rollenverteilung

Es arbeiteten drei echte parallel ausführende Agents und ein Integrator:

1. **Technical Art:** Higgsfield-Inventur, Cleanup, Rig-/Morph-/Gewichtserhaltung und Blender-Regressionen; unabhängiger Review der Wiederherstellung und der Baker-Reparaturen.
2. **World / Assets:** Drive-Rekonstruktion, Recovery-Tool, zehn Produktionsprompts, unabhängiger Baker-Review und eigenständige Fabrica-Produktion.
3. **Engine / QA:** vorhandener CharacterCore als Bewegungsautorität, echte GLB-/PBR-/Kapseltests, Taberna-Ursachenbehebung, neutraler Rendernachweis und wiederverwendbarer Engine-Runner.
4. **Lead Integrator:** gemeinsame Basis und Pfadbesitz, Cycles-Baker, konkrete unabhängige Gegenprüfung, Sicherheits-/Gewichts-Review, Dokumentation, Git-Diff und Auslieferungsnachweise.

Die Prüfrollen sind keine Behauptung vollständiger Fehlerfreiheit. Fehlgeschlagene Gegenproben wurden erhalten; Grenzen wurden nach Befunden verschärft, nicht für ein grünes Ergebnis gesenkt.

## Ausführung und verbleibende technische Grenzen

Lokale Blender-CPU-Render und echte Headless-Godot-Import-/Physikprüfungen sind nachgewiesen. Die lokale Umgebung besitzt keinen nutzbaren Grafikdisplay; der X11-Versuch scheitert konkret an gesperrten Unix-Sockets. Ein Dummy-Renderer wird vom neuen Render-Gate ausdrücklich abgelehnt. `.github/workflows/aeterna-asset-production-gates.yml` stellt deshalb einen separaten überprüfbaren Xvfb-/Software-OpenGL-Weg bereit. Seine tatsächliche Ausführung und sein Ergebnis werden erst nach dem Push ergänzt. Ein vorbereiteter Workflow zählt nicht als bestandener Render.

Eine direkte Godot-Editor-MCP-Verbindung ist weiterhin nicht nachgewiesen. Lokale Engine-Binärdateien ersetzen diese für die ausgeführten Tests. Android-Gerät, Adreno-/Mali-Lauf, Installation, Signatur, FPS, Leistungsaufnahme und Temperaturen wurden hier nicht gemessen. Es gibt aus diesem Abschnitt keine neue als fertig ausgegebene APK.

Große Originale und Produktionsdateien liegen im angegebenen Projektziel; Repositoryänderungen enthalten reproduzierbaren Quellcode, Verträge und sanitisierte Prüfbelege. [Auslieferungsregister](evidence/aeterna_20261129/artifact_delivery.json). Es erfolgt kein Merge nach `main`.

## Folgestand: vollständige Fabrica-Veredelung und Quellenlieferung

Der aktuelle Folgestand und die tatsächlichen Befundbehebungen stehen im neuesten [DEV_LOG-Eintrag](ASSET_FIRST_DEV_LOG.md), im [Fabrica-Handoff](../../tools/art/valdora_fabrica01/HANDOFF.md) und im [laufenden SESSION_HANDOFF](SESSION_HANDOFF.md). Fabrica-Produktionsrevision 2/r5b ist ein neuer geprüfter Kandidat mit 63.302 Dreiecken, 80 Meshes, 111 Surfaces und 24 Materialien. 24 Blender-/9 Artefakt-/548 Engineprüfungen sind bestanden; die neun Einzelexporte bestehen weitere 188 Prüfungen. Die frühere r3-Geometrie und ihre Belege werden als historische Revision erhalten.

Der [reale CI-Nachweis auf e8384c7](evidence/aeterna_20261129/ci_e8384c7/ci_run_summary.json) bestätigt erstmals tatsächliches Compatibility-Rendering des ursprünglichen Kandidaten. Der neue opt-in COLOR-Shaderpfad verlangt eine eigene weitere CI-Prüfung. Software-OpenGL ist keine Adreno-/Mali- oder Android-Abnahme. Der Taberna-CI-GLB ist bytegleich zur gesicherten lokalen Datei; bei anderen Läufen werden Nachweise nur ihrem eigenen gemessenen GLB-Hash zugeordnet.

Zwei unmittelbar benachbarte Fabrica-Builds mit identischen JSON-Daten unterschieden sich in genau zwei Binärbytes eines Dach-Tangentenbuffers (maximaler float32-Unterschied ungefähr 0,00010002). [Die Analyse](evidence/aeterna_20261129/fabrica_r5_r5b_binary_variation.json) bewahrt diesen Befund. Deshalb werden keine ungeprüften Zusagen bitidentischer Exportdateien gemacht und unterschiedliche Datei-Hashes niemals als identisch ausgegeben.

Der [statische Quellaudit](evidence/aeterna_20261129/source_diff_audit.json) hat 34 Dateien geprüft, 0 Fehler gefunden und189 Referenzen ausdrücklich nicht statisch aufgelöst. [Sein Vertrag](../../tools/integration/SOURCE_DIFF_AUDIT.md) beschreibt diese Grenze. Die neuen GDScripts wurden zusätzlich tatsächlich in Godot geladen bzw. kompiliert. Der ZIP-Paketer prüft beide Commitseiten auf echte Textdaten, erhält Arbeitskopie und normalen Index, prüft ZIP-CRC/Dateibytes und rekonstruiert über einen isolierten Git-Index exakt den Zielbaum.
