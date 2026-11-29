# AETERNA – tatsächlicher Produktions- und Integrationsstand

Stand: 29. November 2026. Arbeitsbranch: `feature/aeterna-production-foundation-20261129`.

Dieser Abschnitt stellt die vorhandenen Produktionsquellen wieder her, schließt konkrete Lücken der Asset-Pipeline und prüft vollständige Gebäudekandidaten früh in Godot. Er ist keine fertige Gesamtspiel- oder Android-Abnahme. Die vier Drehbuchbände und die vorhandene platzierte Welt bleiben erhalten.

## Aktueller Quell- und Prüfstand

| Bezug | Stand dieser Konsolidierung |
| --- | --- |
| Aktueller Code | [`e1c08d2a16bcf77ae231193a09488c766e02d26d`](https://github.com/Ullmann27/Imperathen/commit/e1c08d2a16bcf77ae231193a09488c766e02d26d) auf dem oben genannten Entwicklungsbranch |
| Integration | [Entwurfs-PR #221](https://github.com/Ullmann27/Imperathen/pull/221); kein Merge nach `main` |
| Vollständiger aktueller CI-Lauf | [46282150368](https://github.com/Ullmann27/Imperathen/actions/runs/46282150368) auf `e1c08d2…` **erfolgreich abgeschlossen**; tatsächliche Berichte und Bilder sind gesichert |
| Vorheriger erhaltener Fehlversuch | [`46280632004`](https://github.com/Ullmann27/Imperathen/actions/runs/46280632004) auf `16b861e585cfbf58fa4e74da0ebf6637a2ac49cd`: Taberna-Import/Physik bestanden, sichtbarer Taberna-Render am Clippinggate fehlgeschlagen; spätere Fabrica-Stufen nicht ausgeführt |
| Aktueller Fabrica-Kandidat | Produktionsrevision 3, neuer **CI-e1-Export**: **67.267 Dreiecke, 82 Meshes, 113 Surfaces, 24 Materialien**; **558 Engine- und 251 tatsächliche Renderprüfungen** bestanden |
| Technische Sichtabnahme | Die konkrete Dach-/Unterseiten-/Prüfbelichtungskorrektur ist in den tatsächlich geprüften Bildern angenommen; vollständige AAA-, Gameplay- und Android-Abnahme bleiben offen |

Dieser CI prüfte die feste Prüfbelichtung von 0,30, eine getrennt gekennzeichnete Referenzaufnahme bei 1,0, die korrigierte Dachgeometrie und alle neun aktuellen Einzelexporte. Materialien, Lichtenergien, Schatten und Clippinggrenzen blieben für die Belichtungskorrektur unverändert. Die tatsächlichen neuen Außen-/Innenbilder wurden anschließend unabhängig angesehen und pixelweise nachgerechnet. In allen acht vom Technical-Art-Reviewer gesichteten Godot-/Blender-Bildern liegen **null Pixel mit einem Farbkanal ab 254 und null nahezu weiße Pixel** vor. Die früheren Fabrica-Hauptdateien r5b/CI0160 bleiben wegen ihres sichtbaren Dachfehlers **zurückgezogen**.

| Aktueller CI-Prüfpfad | Tatsächliches Ergebnis |
| --- | --- |
| Taberna | 608 Import-/Physikprüfungen und 310 Renderprüfungen bestanden |
| Fabrica | 558 Import-/Geometrie-/Physikprüfungen und 251 Renderprüfungen bestanden |
| Baker-Prüfblatt | 16 Import-/PBR-Prüfungen und 20 Renderprüfungen bestanden |
| Neun Fabrica-Einzelexporte | Neun von neun tatsächlichen separaten Importläufen, zusammen 206 Headless-Prüfungen bestanden |
| Produktions-Farbimport und Editor-Reimport | 56 Prüfungen bestanden |
| Native Review-Negativkontrollen | 24 Prüfungen bestanden |

[CI-Gesamtnachweis](evidence/aeterna_20261129/ci_e1c08d2/ci_run_summary.json), [Sichtreview des Integrators](evidence/aeterna_20261129/ci_e1c08d2/visual_review.json) und [unabhängiger Technical-Art-Sichtreview](evidence/aeterna_20261129/ci_e1c08d2/independent_visual_review.json) binden die Ergebnisse an die tatsächlichen Dateien. Der [Session-Handoff](SESSION_HANDOFF.md) verbindet die Quellen und verbleibenden Grenzen. Software-OpenGL und die angenommene technische Korrektur sind keine Android- oder Gesamtspielabnahme.

## Ausgangsrevision und vorhandene Architektur

Zu Beginn dieses Produktionsabschnitts wurde GitHub tatsächlich erneut gelesen. Die damals bestätigten Ausgangs- und Nebenlinien sind:

| Linie | Commit | Behandlung |
| --- | --- | --- |
| PR #218 / `integration/aeterna-final-20261128` | `fec7bcbdb46213b1b0ab4b9e6e10edb353891441` | Vorhandene Integrationsgrundlage |
| PR #219 / `feature/valdora-taberna01-asset-pipeline-20261129` | `f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01` | Tatsächliche Basis dieses Branches |
| `fix/aeterna-final-youth-ground-contact-20261129` | `40d2aa957de4412f7c049a0ff0f5af47fe688542` | Separater Fix; kein Vorfahr der Basis, hier nicht integriert |
| `fix/aeterna-final-market-replenishment-20261129` | `0e84f727147a944a996f19988235cd796c912297` | Separater Fix; kein Vorfahr der Basis, hier nicht integriert |

Die ursprüngliche Basis `f1c8bff…` enthält **5.188 versionierte Dateien und 276 GDScript-Dateien unter `prototype/scripts/`**. [Die damalige Inventur](evidence/aeterna_20261129/repository_inventory.json) bleibt als Ausgangsnachweis mit Git-Blob-IDs und vorhandenen Pfaden erhalten.

Die [aktuelle Git-Inventur auf `e1c08d2…`](evidence/aeterna_20261129/integration_inventory_e1c08d2.json) zählt dagegen **5.401 versionierte Dateien**, **284 GDScript-Dateien unter `prototype/scripts/` einschließlich Tests** und **276 Runtime-GDScripts ohne Testverzeichnis**. Gegenüber der Basis sind 225 Dateipfade hinzugekommen oder geändert; dazu gehören zahlreiche echte Prüfbelege. Im gesamten Repository sind 604 `.gd`, 11 `.tscn`, 271 `.glb`, 63 `.blend`, 597 `.json` und 45 `.gdshader` versioniert. Diese Zählung beschreibt exakt den genannten Commit, nicht spätere Dokumentationscommits. Ein sparsamer Textcheckout ist kein Befund fehlender Binärdateien im Repository. Tatsächlich eingelesene GLBs werden einzeln benannt; die Inventur behauptet keine vollständige Prüfung sämtlicher historischer Binärassets.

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

## Implementierte und geprüfte Produktionsgrundlagen

### Kontrolliertes Cleanup

`cleanup_imperial_asset.py` isoliert ausdrücklich ausgewählte Familien in neuen Produktionsdateien. Es prüft Maßstab, Transformationen, kontrollierte Topologieoptionen, kleine Mesh-Inseln, UVs, Normalen/Tangenten, Materialien, Texturen und tatsächlichen GLB-Export. Boden- und Griffpivots sind getrennt; Weltgeometrie und Marker dürfen durch einen reinen Pivotwechsel nicht wandern. Statische LODs benötigen explizite meshbezogene Reduktions- und gemessene Oberflächenfehlergrenzen.

Ein realer Befund zeigte, dass Blender-Bibliotheken über Shader-Objektzeiger, Custom Properties oder Editor-Bone-Shapes ungewollte Objekt-Datablocks einschließen können. Die Pipeline prüft deshalb den tatsächlichen ID-Verweisgraphen und die gesamte Objektmenge nach dem Reload. Nicht ausgewählte Mesh-Vorfahren werden blockiert. Generierte und bereits gepackte Bilder werden entsprechend dem tatsächlichen Blender-Verhalten unterschiedlich behandelt. Der vollständige Vertrag und aktuelle Prüfzahlen stehen in [ASSET_CLEANUP_CONTRACT.md](ASSET_CLEANUP_CONTRACT.md).

**Die ursprüngliche positive Erwachsenenfigur-Roundtrip-Prüfung genügte nicht für Skinning-Erhaltung.** Der anschließende Integratorbefund wurde tatsächlich reproduziert: Der Blender-Exporter reduzierte fünf Gewichte von je 0,2 auf vier von je 0,25; außerdem entfernte er positive Einflüsse bis einschließlich 0,0001. Die Tunika der realen Erwachsenenfigur enthält einen solchen kleinen Einfluss. Dieser Cleanup-Kandidat wird daher zurückgezogen und vor der Ausgabe gesperrt. Seine Original-GLB bleibt unverändert. Die frühere Datei ist kein freigegebenes Charakterergebnis. Finger-, Twist-, Deformations- und Materialarbeit bleibt erforderlich.

### Texturwerkstatt und echter Cycles-Baker

`prepare_pbr.py` übernimmt vorhandene Tangent-Normals, konvertiert DirectX-Grün ausdrücklich und verwendet einen gemeinsam geprüften ORM-Packer. `bake_pbr.py` projiziert echte High-/Low-Geometrie mit Cycles CPU. Es erzeugt Albedo, Normal, AO, Roughness, Metallic, ORM, eine isolierte Blender-Datei und ein selbständiges GLB. Die Albedo enthält keine multiplizierte AO.

Ein Low-only-Abdeckungspass und ein High-to-Low-Pass müssen exakt dieselben Zieltexel erreichen. Eine zusätzliche dreiecksweise Prüfung verhindert falsche Erfolge bei nicht gerasterten UV-Inseln. Nicht unterstützte Materialeigenschaften werden ausdrücklich abgewiesen. Effektive OBJECT-Materialslots werden auf der temporären Kopie korrekt normalisiert; der gewählte UV-Atlas und vorhandene Marker werden im tatsächlichen Export nachgeprüft.

**27 Python-Tests und acht echte Blender/Cycles-Regressionen sind nachgewiesen und wurden im CI16 erneut bestanden.** Der positive analytische Test erreicht 13.456 Zieltexel ohne Projektionslücke. Ein unabhängiger Wiederholungslauf der vorherigen Fehlerproben bestätigt die Reparaturen. Der archivierte erste Baker-Testexport bestand außerdem **13 tatsächliche Godot-Import-/PBR-Prüfungen**; diese Zählung gehört zu seinem damaligen Prüfstand. Die Testfläche ist kein neues historisches Produktionsasset. [Werkstattvertrag und reproduzierbare Aufrufe](../../tools/art/asset_materials/README.md), [Cycles-Beleg](evidence/aeterna_20261129/cycles_regression.json), [archivierter Godot-Beleg](evidence/aeterna_20261129/cycles_godot_summary.json).

### Zehn vollständige Produktionsprompts

[PRIORITY_ASSET_PROMPTS.md](PRIORITY_ASSET_PROMPTS.md) und `tools/art/priority_asset_prompts.json` enthalten die zehn angeforderten Familien mit jeweils vollständigem Global Style Lock, funktionalem Bedarf, tatsächlichen Wiederverwendungspfaden und Freigabegrenzen. 39 vorgeschlagene IDs sind als Produktionsbedarf gekennzeichnet. Die Prompts sind keine angeblich erzeugten Modelle; es wurde keine kostenpflichtige Generierung gestartet.

## Taberna 01 – tatsächliche Ursachenbehebung und Engine-Test

Der vorhandene Generator wurde unter Blender 4.3.2 reproduzierbar ausführbar gemacht. Die Ausgabe erhält **116 Baugruppen, 75.818 Dreiecke, 18 Materialien, 54 eingebettete Texturbilder und 146 GLB-Material-Primitives**.

Die bisherigen 45 geometrischen Strahlen übersahen einen realen Durchgangsfehler: Die echte CharacterCore-Kapsel blieb an der hinteren Küchentür an der Kochstelle hängen. Die Ursache wurde durch Verschieben der vollständigen Kochstellengruppe um 65 cm nach innen behoben. Keine Kollision wurde entfernt. Der identische Test scheitert am alten Modell und besteht am korrigierten. Anschließend wurden ein 81-mm-Sockelspalt durch Verlängern ausschließlich der untersten vorhandenen Steine und schwebende Möbelgruppen durch eine zusammenhängende Bodenkorrektur behoben.

Das frühere lokale Gate bestand **605 von 605 Prüfungen** unter der tatsächlich installierten `4.7.2.stable.official.ed1daf0bf`: echter Import, PBR-Kanäle, 116 konkave Mesh-Kollisionen, fünf CharacterCore-Laufwege und eine Wand als Negativkontrolle. Die Charakterkapsel ist 1,78 m hoch und hat 0,29 m Radius. Die simulierte Testdauer ist kein Performance-Benchmark.

Prüfsummen des erhaltenen Taberna-Kandidaten:

- GLB: `7eeaf093535b5b2bd783a4f50f849af3fab1328ec9b2e755aaad451d8b360376`
- Blender-Datei: `2c7b266a0bd7c9a6c97892914e1b6375462881d5aca31d63c522c5054890de1f`

Beide Dateien wurden nach dem Hochladen erneut vollständig heruntergeladen und per SHA-256 verglichen. Fünf neutrale Cycles-Ansichten und ein zusätzlicher rückseitiger Innenraum-Cutaway zeigen Hülle, Gaststube, Küche und beide Schlafräume. Der Zusatzrender verändert die gehashte Blender-Datei nicht.

Der vorangegangene CI16 bestätigte **608 Import-/Physikprüfungen** für genau denselben GLB-Hash. Sein nachfolgender sichtbarer Render scheiterte bei **307 Prüfungen an genau einem Clippingbefund**: 44.312 von 691.200 Pixeln erreichten in mindestens einem Farbkanal den Wert 254 oder höher, entsprechend 6,41088 % bei maximal erlaubten 1 %. Nahezu weiße Pixel gab es keine. [CI16-Enginebeleg](evidence/aeterna_20261129/ci_16b861_failed/taberna-gate/summary.json), [erhaltener Renderfehler](evidence/aeterna_20261129/ci_16b861_failed/taberna-gate/render_report.json), [Belichtungskorrektur](evidence/aeterna_20261129/exposure_correction/report.json).

Der aktuelle CI-e1 bestand auf demselben GLB erneut **608 Engineprüfungen und jetzt 310 tatsächliche Renderprüfungen**. Die neue Aufnahme bei Belichtung 0,30 besitzt null geclippte Pixel. Die separat gespeicherte Aufnahme bei 1,0 ist bytegleich zum alten fehlgeschlagenen Taberna-Bild und reproduziert dessen 44.312 geclippte Pixel. Dieser Kontrollframe bleibt ausdrücklich Diagnose; seine Fehlwerte werden nicht als angenommene Aufnahme ausgegeben. Die Materialalbedo blieb unverändert. [Aktueller Gesamtgate](evidence/aeterna_20261129/ci_e1c08d2/taberna-gate/summary.json), [aktueller Renderbeleg einschließlich Kontrolle](evidence/aeterna_20261129/ci_e1c08d2/taberna-gate/render_report.json).

**Visuelle Endabnahme bleibt offen:** Dach-/Bodenwiederholungen, Möbelkanten, individuelle Nutzungsspuren und stärkere Differenzierung der Gästezimmer benötigen weitere Veredelung. Die bestandenen Import-/Physikprüfungen erfinden keinen AAA-Qualitätsnachweis. [Alter Durchgangsfehler](evidence/aeterna_20261129/taberna_before_fix_failures.json), [archivierter lokaler Godot-Beleg](evidence/aeterna_20261129/taberna_godot_summary.json), [Innenraum-Renderbeleg](evidence/aeterna_20261129/taberna_interior_render_receipt.json).

## Fabrica 01 – aktueller Kandidat und erhaltene Vorstufen

Die eigenständige 8,8 × 8,4 Meter große Schmiede besitzt zwei echte Durchgänge, acht Fensteröffnungen, ein getrenntes Ziegeldach mit Rauchöffnung, heiße und kalte Arbeitszonen, Esse, Amboss, Kohle, Werkbank, Wasserbecken, Regal, Rohlinge, Brennholz und Beleuchtung. Vorhandene Familien-/Schmiede-Geometrie und die geprüften Taberna-Materialhelfer wurden gezielt weiterverwendet. Die bestehende Nerva-Schmiede wurde nicht überschrieben.

Acht Werkzeuge liegen als eigene GLBs vor: Kreuzschlaghammer, Holzhammer, lange Zange, Meißel, Runddorn, Feile, Schürhaken und Arbeitsmesser. Jeder Export enthält echte `SOCKET_RIGHT_HAND`, `SOCKET_HIP` und `Handle_Grip`-Rahmen; Hand und Griff stimmen am lokalen Ursprung überein. Der Doppelblasebalg wird zusätzlich separat mit einem kombinierten Clip aus zwei Gelenkrotationen und zwei Morph-Kanälen ausgegeben. Diese Marker und Clips erfinden noch keine autoritative NPC-Arbeitstransaktion.

### Produktionsrevision 3, aktueller CI-e1-Export und lokaler r6b-Vorläufer

| Artefakt | SHA-256 des aktuellen CI-e1-Laufs |
| --- | --- |
| Haupt-GLB | `2d98af223b3797a6e4e6484161378f4d1de3b884fe80e01f2bf47f3922bac3d3` |
| Editierbare Blenderdatei | `a67d8fe67c26d8c75939ad6bce459399a736376627810816f3c417f0c47b57a8` |
| Enginevertrag | `6c5e8b3a4a4e3768f555739a00098882baf8202138ff62f3d341d30c04a5d96e` |

Der aktuelle CI-Kandidat enthält **67.267 Dreiecke, 82 Meshes, 113 Surfaces und 24 Materialien**. Acht neutrale CPU-Cycles-Ansichten sind tatsächlich gespeichert. Seine Hauptdatei ist nicht bytegleich mit dem zuvor lokal geprüften r6b-GLB `6f8b924a9814571f87da5fa6a3c71729fdd5d5a49083256c8685eb9a00282b0f`; deshalb erhält der CI-Export eigene Prüf- und Bildnachweise. Die lokale Blenderdatei `862f4cc6a5544fadac20357c4a83873e68c6c840b50b21a03c6666694a1659c3` bleibt separat erhalten. [Aktueller CI-Baubericht](evidence/aeterna_20261129/ci_e1c08d2/fabrica/build_report.json).

Bereits der lokale Vorläufer bestand 29 Authoringprüfungen, zehn Artefaktprüfungen und neun echte Blender-Orientierungsregressionen. Der unabhängige Gegentest am alten Sparrenmesh bestätigte 609 → 0 widersprüchliche gemeinsame Kanten bei erhaltenen Vertices, Flächen, UV-Ecken, Farben und Markern. [Lokaler r6b-Baubericht](evidence/aeterna_20261129/roof_correction/r6b_build_report.json), [unabhängiger Gegenbeleg](evidence/aeterna_20261129/roof_correction/orientation_independent.json).

Die Dachursache lag bereits vor dem Export: Der ursprüngliche Akkumulator trennt die Vertices je Fläche. Die globale Normalenneuberechnung behandelte dadurch Flächen als offene Inseln und kehrte zahlreiche korrekt vorgegebene Richtungen um. Der neue Helfer `surface_orientation.py` analysiert exakt gleiche Koordinaten, verschweißt aber keine produktiven Vertices. Nur eindeutig geschlossene Komponenten erhalten eine konsistente, über Volumen belegte Außenrichtung; offene Schalen und UV-Nähte behalten ihre vorgegebene Orientierung. Zwei zusätzliche geschlossene Baugruppen bilden die tatsächliche 26-mm-Holzunterseite des Hauptdachs und der erhöhten Haube. Die Rauchöffnung bleibt frei. Ein Abschalten des Culling dient nicht als Reparatur.

Der lokale r6b-GLB bestand zunächst **558/558 echte Godot-4.7.2-Prüfungen**: sechs Wege mit zehn Abschnitten, Wand-Negativkontrolle, sieben Dachbaugruppen ohne gerichtete Kantenkonflikte, vier einseitige Unterseitenkontakte und eine freie Rauchöffnung. Dieser frühere Beleg ist ein **Headless-Import-/Geometrie-/Physiknachweis**. [Lokale Summary](evidence/aeterna_20261129/roof_correction/r6b_godot_summary.json), [lokaler Enginebericht](evidence/aeterna_20261129/roof_correction/r6b_godot_engine_report.json).

Der aktuelle CI-e1 führte **558 Engineprüfungen und 251 tatsächliche Renderprüfungen** neu gegen den oben benannten Haupt-GLB aus. Der versionierte einseitige Shader blieb für alle 113 Fabrica-Surfaces aktiv; die Korrektur wurde nicht durch Culling-Abschaltung verdeckt. Im tatsächlichen Außenbild sind die zuvor fehlenden Dachflächen geschlossen; die Innenaufnahme zeigt die reale Holzunterseite und Sparren. Beide Bilder besitzen null geclippte und null nahezu weiße Pixel. Der Farbmasken-Kontrollrender bestätigt zusätzlich eine messbare Bildänderung auf 21 Surfaces. [Aktueller Gesamtgate](evidence/aeterna_20261129/ci_e1c08d2/fabrica-gate/summary.json), [Renderbeleg](evidence/aeterna_20261129/ci_e1c08d2/fabrica-gate/render_report.json), [unabhängiger Bildreview](evidence/aeterna_20261129/ci_e1c08d2/independent_visual_review.json).

Alle **neun aktuellen Einzelexporte bestehen zusammen 206 eigene Headless-Importprüfungen**. Die alten 188 Einzelprüfungen gehören ausschließlich zu den früheren Werkzeug-/Blasebalgdateien. Acht lokale Wiederholungsimporte waren zuvor extern mit Signal 9 beendet worden, bevor Assetchecks liefen; dieser Infrastrukturversuch bleibt erhalten. Nur das Arbeitsmesser hatte in jenem lokalen Versuch 20 Checks bestanden. Der vollständige aktuelle CI-Nachweis ersetzt keine alten Fehlerprotokolle und behauptet keine Einzel-GPU-Render oder NPC-Arbeitstransaktionen. [Aktuelle neun Einzelimporte](evidence/aeterna_20261129/ci_e1c08d2/fabrica-individual-gates/summary.json), [erhaltener Infrastrukturversuch](evidence/aeterna_20261129/roof_correction/individual_local_infrastructure_attempt.json).

**Die konkrete technische Dach- und Belichtungskorrektur ist im gesichteten Umfang angenommen; eine AAA-Endfreigabe erfolgt nicht.** Insbesondere die deutlich wiederholte Holzmaserung der Unterseite, regelmäßige Dach-/Bodenmuster und teilweise einfache Möbel-/Werkzeugkanten bleiben sichtbar. Die dunklere technische Innenaufnahme ist keine Abnahme der späteren Spielbeleuchtung. Historische Detailprüfung, Materialveredelung, LOD, Gameplay-Anbindung und Android bleiben eigene offene Gates.

### Historische Vorstufe r3

Der damalige lokale Lauf r3, Berichtrevision 1, enthielt 52.629 Dreiecke, 73 Meshes, 103 Materialflächen und 15 Materialien. 24 Blender-Prüfungen, acht Ausgabeprüfungen und 426/426 Engineprüfungen einschließlich sechs Kapselwegen und Wand-Negativtest bestanden für GLB-SHA256 `77d46dcab33b824e1a9b683a8d805c96e568e21dfb896c279d2b732ef6f0a1b0`.

Die damalige Sichtprüfung entdeckte überlagerte Bodenflächen; Fundament und Mörtelbett wurden an ihrer Ursache korrigiert. Sechs neutrale Ansichten blieben erhalten. Die anschließend verlangte Veredelung ergänzte Ruß-/Hitzealterung, Asche, Werkbankgebrauchsspuren und kleine Arbeitsstücke. Diese historischen Schritte werden nicht erneut als neue Produktion gezählt. Historische Detailfreigabe, LOD, eigentliche Welt-/Smart-Object-Anbindung und Android bleiben auch am aktuellen Kandidaten offen.

## Tatsächliche Prüfrollen

Es arbeiteten drei echte parallel ausführende Agents und ein Integrator:

1. **Technical Art:** Higgsfield-Inventur, Cleanup, Rig-/Morph-/Gewichtserhaltung und Blender-Regressionen; unabhängiger Review der Wiederherstellung und der Baker-Reparaturen.
2. **World / Assets:** Drive-Rekonstruktion, Recovery-Tool, zehn Produktionsprompts, unabhängiger Baker-Review und eigenständige Fabrica-Produktion.
3. **Engine / QA:** vorhandener CharacterCore als Bewegungsautorität, echte GLB-/PBR-/Kapseltests, Taberna-Ursachenbehebung, neutraler Rendernachweis und wiederverwendbarer Engine-Runner.
4. **Lead Integrator:** gemeinsame Basis und Pfadbesitz, Cycles-Baker, konkrete unabhängige Gegenprüfung, Sicherheits-/Gewichts-Review, Dokumentation, Git-Diff und Auslieferungsnachweise.

Die Prüfrollen sind keine Behauptung vollständiger Fehlerfreiheit. Fehlgeschlagene Gegenproben wurden erhalten; Grenzen wurden nach Befunden verschärft, nicht für ein grünes Ergebnis gesenkt.

## Ausführung und verbleibende technische Grenzen

Lokale Blender-CPU-Render und echte Headless-Godot-Import-/Physikprüfungen sind nachgewiesen. Die lokale Umgebung besitzt keinen nutzbaren Grafikdisplay; der X11-Versuch scheitert konkret an gesperrten Unix-Sockets. Ein Dummy-Renderer wird vom Render-Gate ausdrücklich abgelehnt. `.github/workflows/aeterna-asset-production-gates.yml` wurde tatsächlich mit Xvfb und Software-OpenGL ausgeführt. Der aktuelle Lauf auf `e1c08d2…` bestand alle aufgezeichneten Stufen; seine tatsächlichen Dach-/Unterseiten-/Belichtungsbilder wurden zusätzlich angesehen. Frühere Fehlerbilder und Fehlläufe bleiben erhalten. Software-OpenGL auf llvmpipe ist keine Adreno-/Mali-Abnahme.

Eine direkte Godot-Editor-MCP-Verbindung ist weiterhin nicht nachgewiesen. Lokale Engine-Binärdateien ersetzen diese für die ausgeführten Tests. Android-Gerät, Adreno-/Mali-Lauf, Installation, Signatur, FPS, Leistungsaufnahme und Temperaturen wurden hier nicht gemessen. Es gibt aus diesem Abschnitt keine neue als fertig ausgegebene APK.

Große Originale und Produktionsdateien sind mit Hashbelegen separat gesichert; Repositoryänderungen enthalten reproduzierbaren Quellcode, Verträge und sanitisierte Prüfbelege. Das [ursprüngliche Auslieferungsregister](evidence/aeterna_20261129/artifact_delivery.json) bleibt als historischer Nachweis erhalten. Aktuelle r6b-Sicherung, Readback und Grenzen stehen im [Session-Handoff](SESSION_HANDOFF.md). Ein alter lokaler Artefaktpfad beweist nach einem Umgebungsneustart nicht, dass die Binärdatei bereits erneut heruntergeladen wurde. Es erfolgt kein Merge nach `main`.

## Historische CI-, Export- und Quellennachweise

Fabrica-Produktionsrevision 2/r5b enthielt 63.302 Dreiecke, 80 Meshes, 111 Surfaces und 24 Materialien. 24 Blender-, neun Artefakt- und 548 damalige Engineprüfungen waren bestanden; die damaligen neun Einzelexporte bestanden weitere 188 Prüfungen. Die spätere tatsächliche Sichtprüfung erkannte trotzdem fehlende Dachflächen. Diese Zahlen bleiben Beobachtungen der alten Dateien und Gate-Versionen.

| Historischer Fabrica-Haupt-GLB | Aktueller Status dieser Variante |
| --- | --- |
| Lokal r5b `c7fe965308a3c0a5e478fa2be049918d055d5262067192e441e7348340c814c5` | **withdrawn_visual_roof_defect**; keine aktuelle Dach- oder Sichtfreigabe |
| CI0160 `3b84a1b61fee7a4f2a9e5f9d9867ca2faac334ec3b721b435efd59aeb2e587e2` | **withdrawn_visual_roof_defect**; damaliger technischer Render-PASS durch anschließenden Sichtbefund begrenzt |

Der [reale frühere CI-Nachweis auf e8384c7](evidence/aeterna_20261129/ci_e8384c7/ci_run_summary.json) bestätigt einen damaligen Compatibility-Lauf des ursprünglichen Kandidaten. Er ist kein Nachweis für den späteren Farbimport-, Dach- oder Belichtungsstand. Der Produktionsadapter für Vertexfarben und sein echter Editor-Reimport wurden inzwischen im CI16 mit 56 Prüfungen bestätigt. [CI16-Receipt](evidence/aeterna_20261129/ci_16b861_failed/receipt.json). Alle Binärnachweise bleiben an ihren eigenen gemessenen GLB-Hash gebunden.

Zwei unmittelbar benachbarte Fabrica-Builds mit identischen JSON-Daten unterschieden sich in genau zwei Binärbytes eines Dach-Tangentenbuffers (maximaler float32-Unterschied ungefähr 0,00010002). [Die Analyse](evidence/aeterna_20261129/fabrica_r5_r5b_binary_variation.json) bewahrt diesen Befund. Deshalb werden keine ungeprüften Zusagen bitidentischer Exportdateien gemacht und unterschiedliche Datei-Hashes niemals als identisch ausgegeben.

Der Vergleich zwischen lokalem r5b und CI0160 bestätigte zusätzlich identische orientierte Position-Dreiecke bei abweichender Binäranordnung und zwei geringfügig unterschiedlichen Tangentenkomponenten. Er bestätigte zugleich denselben geometrischen Dachfehler; Gleichheit ersetzt keine Qualitätsprüfung. [Semantischer Vergleich](evidence/aeterna_20261129/roof_correction/ci_semantic_comparison.json), [damaliger Sichtbefund](evidence/aeterna_20261129/ci_0160afc/visual_review.json).

Der [frühere statische Quellaudit](evidence/aeterna_20261129/source_diff_audit.json) prüfte 34 Dateien, fand 0 Fehler und ließ 189 Referenzen ausdrücklich unaufgelöst. Der [Audit des Belichtungsfolgepatches](evidence/aeterna_20261129/exposure_correction/source_diff_audit.json) erfasst 41 Dateien, 0 Fehler und 314 ungelöste Referenzen. [Sein Vertrag](../../tools/integration/SOURCE_DIFF_AUDIT.md) beschreibt diese Grenze; ungelöste Verweise sind keine geprüften Aufrufe und der Audit ist kein Compilerersatz. Die neuen GDScripts wurden zusätzlich tatsächlich in Godot geladen beziehungsweise geparst. Der ZIP-Paketer prüft beide Commitseiten auf echte Textdaten, erhält Arbeitskopie und normalen Index, prüft ZIP-CRC/Dateibytes und rekonstruiert über einen isolierten Git-Index exakt den Zielbaum. Die aktuellen CI- und Sichtbelege sind oben gebunden; dauerhafte Binärlieferlinks und das separat geprüfte Quellenpaket werden über DEV_LOG, Register und Handoff zugeordnet.
