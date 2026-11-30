# Taberna und Fabrica: Runtime-Wiederherstellung im gemeinsamen Nullstand

Stand: 30.11.2026. Arbeitszweig `integration/nullstand-complete-20261130`, lokale Basis `e651910b48ad314c94a16dfe3539c4ecd1b214ed` auf dem wiederhergestellten Quellstand `d9cad7507ecd55beb8718e42c954c8b30d295785`. Der hier beschriebene Workplace-Patch ist bei Erstellung dieses Belegs noch nicht committiert. Eine Gesamtfreigabe oder APK-Freigabe wird nicht erklärt.

## Quellbefund und Umfang

Im vollständigen ursprünglichen Nullstand fehlten vier der fünf vom bestehenden Stage-Vertrag geforderten Dateien: `authored_workplace_catalog.gd`, `authored_workplaces.gd`, `authored_workplaces_test.gd` und `build_authored_workplaces.gd`. `tools/world/bake_valdora_route_grid.gd` war bereits vorhanden und wird gezielt erweitert. Die frühere Aussage, alle fünf Dateien seien im Ausgangsstand nicht vorhanden, beruhte auf einem unvollständigen Checkout und ist damit korrigiert.

Die geprüften neueren Quellzweige lieferten die gepinnten Original-GLBs beziehungsweise Blender-Autorenquellen, aber keine vollständige Implementierung dieser Runtime-Anschlüsse. Die zwei Originalgebäude bleiben unverändert:

| Gebäude | Originalbytes | SHA-256 | Meshes | Dreiecke |
| --- | ---: | --- | ---: | ---: |
| Taberna | 27.904.796 | `7eeaf093535b5b2bd783a4f50f849af3fab1328ec9b2e755aaad451d8b360376` | 116 | 75.818 |
| Fabrica | 24.344.064 | `2d98af223b3797a6e4e6484161378f4d1de3b884fe80e01f2bf47f3922bac3d3` | 82 | 67.267 |

Die Produktionsdateien liegen unter `prototype/assets/architecture/workplaces/`. Der Builder erzeugt pro Original eine instanzierte `.tscn` und eine `_collision.tres`. Jede Gebäudekollision enthält sämtliche transformierten Originaldreiecke in genau einem `StaticBody3D`. Es werden weder Möbel entfernt noch Kollisionskörper verkleinert. `build_manifest.json` bindet Originalhash, Mesh-/Dreieckszahl, sämtliche Layouttransformationen sowie die Hashes beider erzeugten Dateien. Eine native Wiederinstanzierung prüft vor dem Speichern, dass die Möbeltransformationen tatsächlich in der PackedScene erhalten bleiben.

## Laufzeitverträge

`AuthoredWorkplaces` ist eine statische Szenenprojektion. Die vorhandenen `VillagePopulation`, `NPCBehavior` und `WorldModel` behalten die Identitäten, Entscheidungen, Ressourcen und gespeicherten Beobachtungen. Es entstehen weder ein paralleler Bewegungscontroller noch ein zusätzlicher Ressourcen- oder Save-Datensatz.

Die zwei Gebäude stehen bei Taberna `(-43, 0, -6)` und Fabrica `(-43, 0, -26)`. Die vorhandenen Bewohner Octavia und Nerva verwenden ihre bisherigen Körper, IDs und Aktivitäten an diesen Arbeitsplätzen. Alle zwanzig bestehenden Häuser, die fünfzehn Story-/Wirtschaftsfiguren und insbesondere Sextus' Lehrschmiede mit ihren Aktionskoordinaten bleiben bestehen. Die Bewohnerliste bleibt bei sechsundzwanzig IDs.

`VillageLayout` reserviert die Gebäude und ihre Zugänge für die vorhandenen Gelände-/Dekorationssysteme. Der Terraincode verbraucht die bisherigen Zufallszahlen vor den zusätzlichen Ausschlüssen, sodass das Freistellen dieser Flächen nicht andere bisherige Baum-/Felspositionen verschiebt. Die zwei Szenen werden einmal instanziiert und gehalten; Laufzeit-Streaming oder eine Android-Speicherfreigabe ist damit nicht behauptet.

Die Taberna erhält eine sichtbare Holzrampe an der vorhandenen 15-cm-Schwelle. Sie ist 1,50 m breit, steigt über 1,10 m um 0,15 m und verwendet das Material des Originaltisches. Sichtbares BoxMesh und BoxShape haben dieselbe Transformation. Diese äußere Ergänzung ist getrennt von den weiterhin vollständigen Originalgebäudedreiecken.

Die bestehende `MissionRoute` bleibt einzige Raster-Routenquelle. Ihr globales Raster bleibt bei 0,50 m und 237 × 197 Zellen. Zwei begrenzte Innenraumkacheln ergänzen dieselbe Datei mit 0,125 m Auflösung; insgesamt 20.148 zusätzliche Zellen. Der Bake verwendet die volle Kapsel von 0,29 m Radius und 1,80 m Höhe sowie tatsächliche Boden-/Schwellenstützung. Die Welt-Suchweite bleibt unabhängig von der Auflösung bei 3 m. Kein weiterer globaler Feinraster wird angelegt.

Die bestehende Bewohnerbewegung hebt nur die zwei Workplace-Routinen anhand realer statischer Bodenproben über Schwellen und die vorhandene Westbrücke. Jeder Schritt wird weiterhin durch den echten `CharacterBody3D` auf Kollision geprüft. Bei alten beobachteten Positionen benutzt der vorhandene lokale Rejoin die bestehende MissionRoute als zusätzliche Routenquelle und prüft jeden kurzen Abschnitt mit derselben realen Kapsel. Explizites `GameWorld.setup()` fordert die Wiederherstellung der gespeicherten Bewohnerbeobachtung auch bei unveränderter Spieluhr an.

## Tatsächlich gefundene und behobene Geometrieprobleme

Der gepinnte Taberna-Hash `7eeaf…` ist nicht der spätere vollständige CharacterCore-Traversalkandidat `c62ee837…`. Dessen frühere Erfolge dürfen nicht übertragen werden. Die erste Prüfung der gepinnten Ausgangsgeometrie scheiterte an einer vollständigen Innenroute. Frühere lokale Türdurchgänge belegten diese Verbindung nicht.

In der abgeleiteten Szene werden daher drei vollständige Möbelgruppen gemeinsam mit ihren zugehörigen Geschirr-/Dekorations-/Bankmeshes verschoben. Die exakt gleichen Transformationen fließen in die vollständige Dreieckskollision ein:

| Vollständige Gruppe | Teile | Delta in glTF/Godot-Metern |
| --- | ---: | --- |
| Tisch 02 mit beiden Bänken, Schnitzerei und Tischinhalt | 9 | `(-0,80, 0, 0)` |
| Tisch 01 mit beiden Bänken, Schnitzerei und Tischinhalt | 9 | `(0,65, 0, -0,85)` |
| Vorbereitungstisch mit Schnitzerei, Teig und bemalter Keramik | 5 | `(0,10, 0, 0)` |

Alle 23 konkreten Originalknotennamen, Ausgangspositionen, Deltas und resultierenden Positionen stehen im Bake-Manifest. Die Offsets stammen aus dem vorhandenen `tools/art/valdora_taberna01/traversal_layout.json`, dessen andere Quellbasis ausdrücklich nicht als Gleichheits- oder Abnahmenachweis gilt. Der neue Bake prüft sie gegen die hier gepinnten Originalbytes. Der originale GLB-Hash und der gesamte Dreiecksumfang ändern sich nicht.

Der erste vollständige Runtime-Test auf dem Zwischenpatch meldete 2.999 Prüfungen und vier Fehler. Diese Ergebnisse bleiben ein Fehlerbeleg:

- Die Küchenroute war nur über einen Außen-/Hintereingangs-Umweg erreichbar. Nach Verschieben der Vorbereitungstischgruppe ist sie im neuen Detailraster innerhalb des Hauses und Frontkorridors verbunden. Die unabhängige Rekonstruktion fand 71 Zellpunkte ohne Außenüberschreitung; das ersetzt noch keine native Bewegung.
- Zwei Zwischenpunkte auf dem Fabrica-Pflaster hatten `is_on_floor=true`, aber der zentrale Bodenstrahl traf eine Fase mit `normal.y=0,707102`, knapp außerhalb des unveränderten 45°-Gates. Der Produktionshelper prüft bei ungültigem Zentralstrahl nun zusätzliche reale Stützpunkte innerhalb des Kapsel-Fußabdrucks. Floor-Zustand, statische Layer-Maske, ursprünglicher Winkel und 0,15-m-Höhenlimit bleiben unverändert. Es wird keine toleranzbasierte Bodenfreigabe eingeführt.
- Octavia blieb bei `(-41,36888, 0, -0,60)` hängen. Der Original-Vordachpfosten reicht lokal von `x=1,975…2,125` und `z=5,035…5,185`; ihre vorherige Querroute bei `z=5,40` hatte nur 0,215 m Kantenabstand bei 0,29 m Körperradius. Die vorhandene Polyline läuft nun erst gerade bis `z=6,40` und dann seitwärts. Der Pfosten bleibt vollständig erhalten.

## Prüfstand und Beleggrenzen

Die reguläre neue Acceptance-Datei führt die vollständige Produktionswelt aus. Sie prüft unter anderem sämtliche 429.255 Kollisionsvertices gegen die transformierten Originalmeshes, vorhandene glTF-Farbflächen, alle elf Raumziele ab dem echten Vordereingang, Wandblockaden, Bodenkontakt, Kapseldurchdringung, normales Gehtempo, beide bestehenden Bewohnerroutinen über die Westbrücke und den physischen Rejoin einer alten WorldModel-Speicherposition. Mit `IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1` ist das tatsächlich importierte zivile Originaljugendmodell verpflichtend.

Aktuell bereits belegte, voneinander getrennte Teilprüfungen:

| Prüfung | Ergebnis / Umfang |
| --- | --- |
| Native Gebäudeerzeugung | `AUTHORED_WORKPLACES_BUILD PASS sites=2 errors=0` mit den aktuellen 23 Overrides |
| Unabhängiger bestehender Bake-Vertrag | `NULLSTAND_WORKPLACE_BAKE_VERIFIED` |
| Neu gebackenes Raster | 46.689 globale Proben; 5.520 blockierte Zellen; 20.148 Detailproben in 1,40128 s; JSON 70.241 Bytes |
| Strenge statische Graphprüfung | Alle sechs aktuellen GLB/TSCN/Collision-Ressourcen bestanden; separater Hashbeleg `workplace-static-graphs-current.json` |
| Bestehende Android-Workplace-Payload-Unittests | 18 Tests, 0 Fehler; keine Änderung ihrer Gates |
| Bestehende `village_collision_test.gd` | **191 Prüfungen, 0 Fehler**, Exit 0, keine Enginefehler; 10,99 s |
| Bestehende `npc_behavior_world_test.gd` | **63 Prüfungen bestanden**, Exit 0, keine Enginefehler; 16,90 s |
| Vollweltlauf auf Zwischenpatch | 2.999 Prüfungen / 4 Fehler, oben erklärt; keine Freigabe |
| Vollweltlauf nach den Korrekturen, Versuch 02 | Nach 8,23 s mit SIGKILL beendet, Peak RSS 828.108 KiB, vor den Assertions; weder Pass noch inhaltlicher Testfehler |
| Vollweltlauf nach Speicherfreigabe, Versuch 03 | **PASS: 2.477 Prüfungen, 0 Fehler, alle elf Räume, beide Hin-/Rückroutinen und alter Save-Rejoin.** Originaljugendpflicht aktiv. 78,83 m Traversal, maximale Geschwindigkeit 1,467 m/s; 164,74 s Laufzeit und 829.312 KiB Peak RSS |

Der vollständige Versuch 03 enthält keine `SCRIPT ERROR`, `Parse Error` oder `ERROR`-Zeilen und beendet sich mit Exit 0. Die zusätzliche schlanke Diagnose war vorbereitet, wurde aber nach erfolgreichem Vollweltlauf nicht ausgeführt und ersetzt keinen Nachweis. Die beiden gezielten bestehenden Boden-/NPC-Regressionen sind ebenfalls unverändert bestanden; weitere optionale Wiederholungen sind für diese Übergabe nicht erforderlich.

Die aktuellen Logs, unverändert erhaltenen Fehlerbelege und Prozess-/Hashreceipts liegen unter [evidence/gitlab_recovery_20261130/workplaces](evidence/gitlab_recovery_20261130/workplaces/). Der erfolgreiche Runtime-Receipt bindet die tatsächlich geprüften Workplace-Quellen, Manifest und Raster per SHA-256 an den Arbeitsstand. `workplace-source-handoff.json` enthält zusätzlich die komplette Liste der übergebenen Workplace-Quellen/Assets mit Hashes und die getrennten Prüfumfänge. Er ist keine Behauptung einer bereits vollständig geprüften späteren gemeinsamen Commitrevision.

## Drei getrennte simulierte Review-Schritte

1. **Godot Architect – Quell-/Vertragsreview:** idempotente statische Szenenerzeugung, klar abgegrenzte Runtime-Anschlüsse, bestehende WorldModel-/NPC-Autorität, Originalreferenzen, vollständige Kollision und bestehende Export-/Regressionseinstiege geprüft. Dies ist keine Engine-Abnahme.
2. **Bug-Hunter/QA – Befundreview:** falsch angenommene fehlende fünfte Datei korrigiert, verlorene PackedScene-Overrides durch native Wiederinstanzierung erkannt und korrigiert, reale Innenverbindungs-/Pfostenprobleme von fehlerhafter zentraler Support-Erfassung getrennt. Rasterfeinheit, Körperradius und bisherige Qualitätsgates wurden nicht zur Freigabe abgesenkt.
3. **Lead Integrator – Übergabe:** reproduzierbare Builder-/Grid-/Testbefehle und hashgebundene Teilbelege vorbereitet. Der Root-Agent aktualisiert Index und gemeinsame Revision und führt die vollständige Regression, Motion-/Sprach-/APK-Inhalts-/Signaturgates auf genau dieser gemeinsamen Revision aus. Keine Main-Zusammenführung und keine APK-Auslieferung erfolgt durch diesen Teilauftrag.

## Reproduktion

```sh
godot --headless --path prototype --script ../tools/world/build_authored_workplaces.gd
python3 tools/integration/stage_nullstand_build_inputs.py verify-workplace-bake --report workplace-bake.json
IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 godot --headless --path prototype --script ../tools/world/bake_valdora_route_grid.gd
IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 godot --headless --path prototype --script res://tests/authored_workplaces_test.gd
IMPERATHEN_ISOLATED_TEST=1 IMPERATHEN_REQUIRE_ORIGINAL_YOUTH=1 godot --headless --path prototype --script res://tests/village_collision_test.gd
```

Die Befehle müssen mit der vorgesehenen Godot-4.7.2-Binary und gültigen nativen Originalimports ausgeführt werden. Das Bestehen von Dokumentations-, Quell- oder Strukturprüfungen ersetzt keinen der ausstehenden Runtime-/Auslieferungsnachweise.
