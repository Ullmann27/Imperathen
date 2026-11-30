# IMPERATHEN: Freigabevertrag und noch erforderliche Nachweise

## Ergebnis

Eine erfolgreiche technische Testsuite erfüllt noch nicht den vollständigen Freigabevertrag. Der geprüfte Stand enthält **21 aktive Bewegungsfamilien, 0 eingetragene Sichtfreigaben und 16 offene Anforderungen in 14 Familien**. Für **6 aktive Familien** fehlt im aktuellen zentralen Messlauf eine vollständige Familienmessausgabe.

Diese Feststellungen beruhen auf einer rein lesenden Prüfung des Vertrags, seiner tatsächlichen Validatoren und der angeschlossenen Produzenten. Sie sind kein neu ausgeführtes Gateergebnis. Ein erfolgreicher Abschluss einer laufenden CI-Pipeline wird hier nicht vorausgesetzt.

**Im geprüften Motionvertrag nennt nur `marcus` ausdrücklich das physische Fold7.** Die Reviewstruktur verlangt keine pauschale Bestätigung durch Heinz und verifiziert nicht, ob der eingetragene Reviewer ein Mensch ist. Erforderlich bleibt ein tatsächliches, quellgebunden dokumentiertes Sichturteil. Ein erfolgreich abgeschlossener Motionrecorder ist ausdrücklich von der numerischen und visuellen Akzeptanz getrennt.

## 1. Prüfumfang und Quellenstand

Geprüfter lokaler Commit: `9eec9d9a05191fee65881306d1ff0853911ba3da`.

Projektwurzel: `/home/agent/imperathen_nullstand_20261130`.

Die im Folgenden genannten Repositorypfade beziehen sich auf diese Wurzel. Die vollständigen SHA256-Werte sämtlicher 15 hier gebundener Eingangsdateien stehen in Abschnitt 8 und im begleitenden `release-contract-inventory.json`. Vor und nach der Berichtserstellung wurden dieselben Quellen gehasht. Es wurden keine Produktionsquellen, Importdateien, Qualitätsgrenzen oder CI-Einstellungen geändert und keine Engine gestartet.

Hauptquellen:

- `quality/motion_contract.json`: Familien, Ressourcen, Pflichtprüfungen, Sichtprüfungsszenarien und offene Anforderungen.
- `quality/motion_reviews.json`: tatsächlich registrierte Sichtfreigaben; aktuell `reviews: []`.
- `tools/motion_quality_gate.py`: Inventar-, Mess-, Quellen-, Sicht- und Exportvalidierung.
- `tools/check_prototype.py` und `prototype/tests/motion_quality_measurement.gd`: technische Suite und tatsächlicher Motionrecorder.

Der Vertrag umfasst insgesamt 24 Familien: 21 `active`, 2 `support`, 1 `static`. Die folgenden Aussagegruppen sind getrennt zu lesen: vorhandener Produzent, erfolgreicher Recorderlauf, eingehaltene Messgrenzen, tatsächlich geprüftes Bildmaterial und physischer Gerätenachweis.

## 2. Tatsächlich physische Fold7-Pflichten

### 2.1 Explizite Pflicht innerhalb des Motionvertrags

`quality/motion_contract.json`, **Zeile 64**, verlangt unter `marcus.open_requirements` die unabhängige Sichtabnahme von Gesicht, Haaren und Kleidung über alle vier LODs und auf dem physischen Fold7. Eine Desktopaufnahme allein schließt diesen konkreten Eintrag nicht.

Der Motionvalidator besitzt kein allgemeines Gerätefeld, das für jede Bewegungsfamilie physische Fold7-Daten verlangen würde. Der Marcus-Eintrag blockiert über die allgemeine Regel in `evaluate()`, **Zeile 1258**: Jeder verbliebene `open_requirements`-Eintrag wird als ungelöst gewertet. Daraus folgt keine zusätzliche physische Gerätepflicht für alle übrigen Familien. Andere mögliche Projektanforderungen außerhalb des geprüften Motionvertrags werden damit nicht aufgehoben.

### 2.2 Vorhandene Werkzeuge für tatsächliche Gerätebelege

| Datei / Stelle | Tatsächlich erhobener Nachweis | Aussagegrenze |
|---|---|---|
| `tools/fold7_physical_qa.py`, Funktion `main()`, Zeile 78 | Ausdrücklich ausgewählte ADB-Seriennummer; `SM-F966*`; Emulatorablehnung; mindestens 1.200 echte Sekunden; fortlaufender App-Prozess; reale Frames, Speicher- und Temperaturdaten im gewählten Profil `high` oder `very_high`. Relevante Einzelstellen: Zeilen 88, 103, 106, 109, 125, 147. | Der Ergebnisstatus lautet `measured`, Zeile 152. Damit wird kein pauschaler visueller oder numerischer Gesamt-PASS ausgesprochen. Batterietemperatur ist keine behauptete GPU-Temperatur. Das Werkzeug verlangt jeweils ein gewähltes Profil; aus dieser Auswahl allein folgt keine neue Vorgabe, beide Profile seien für jede Motionfamilie obligatorisch. |
| `tools/render/fold7_render_bench.py`, Zeile 66 | Tatsächliches Fold7, Emulatorablehnung und reale Render-Benchmarkdaten. | `passed` verlangt hier einen abgeschlossenen Lauf mit 16 Ansichten, Zeile 102. Das entspricht keiner automatischen Freigabe aller Bewegungsfamilien. |
| `prototype/tests/fold7_graphics_policy_test.gd`, Zeile 2 | Deterministische Qualitätspolitik und reale RuntimeDisplay-Lebenszyklusanschlüsse. | Kein Gerätebenchmark. Die Eingaben werden in Zeile 94 ausdrücklich als synthetisch bezeichnet; der PASS-Text in Zeile 132 erhält diese Begrenzung. |

Eine bestandene Gruppe `fold7_graphics_policy` kann somit weder den physischen Dauerlauf noch die konkrete Marcus-Sichtprüfung ersetzen. Fehlende Engine-Messadapter können dagegen unabhängig vom Handy erstellt und geprüft werden.

## 3. Erforderliche gerenderte Sichtnachweise

### 3.1 Was der Validator wirklich verlangt

`review_errors()` in `tools/motion_quality_gate.py`, **Zeile 960**, fordert für jede aktive Familie genau einen passenden Datensatz. Er prüft:

| Bedingung | Validierungsstelle |
|---|---|
| Genau ein Datensatz für die Familie | Zeile 965 |
| `status == "approved"`, aktueller `source_fingerprint`, nicht leerer `reviewer` | Zeile 970 |
| Exakte Abdeckung des jeweiligen `review_scope` | Zeile 978 |
| Tatsächliche `.mp4`, `.webm` oder `.gif` unter `docs/` | Zeile 987 |
| Reguläre Datei, mehr als 1.024 Byte, passende SHA256 und keine doppelte Dateizuordnung innerhalb des Reviews | Zeile 991 |
| Fehlerfrei dekodierbare Bewegung: mindestens 0,5 Sekunden, 2 Frames und 32 × 32 Pixel | `capture_errors()`, Zeile 930; Grenzprüfung Zeile 951 |
| Alle geforderten Szenarien durch die Aufnahmen abgedeckt | Zeile 1013 |

Diese Minimalprüfungen des Dateiformats ersetzen nicht die tatsächliche qualitative Sichtprüfung. Eine bloß gesetzte `approved`-Zeile wäre kein belastbarer Nachweis, dass Natürlichkeit, Kontakt, sichtbare Deformation oder Übergänge beurteilt wurden.

**Es gibt keine pauschale vorgeschriebene Bestätigung durch Heinz im Schema.** Der Validator prüft einen benannten Reviewer, nicht dessen Identitätstyp oder eine gesonderte Nutzersignatur. Erforderliche Sichtprüfung darf daher nicht automatisch als allgemeine Wartepflicht auf eine manuelle Nutzerbestätigung dargestellt werden. Die ausdrücklich physische Marcus-Prüfung bleibt getrennt erforderlich.

### 3.2 Betroffene aktive IDs

| Bereich | IDs mit erforderlicher Sichtfreigabe |
|---|---|
| Figuren | `hero`, `marcus`, `original_youth`, `civil_youth`, `frontier_people`, `legacy_people`, `meshy_people`, `battle_rigs`, `regional_workers` |
| Welt und Menge | `distant_ranks`, `village_navigation`, `raid_motion`, `cinematic_people`, `character_core_adapters` |
| Getragene Gegenstände | `service_gear`, `meshy_gear`, `held_story_objects` |
| Tiere und Mechanik | `horse_and_other_animals`, `mounted_units`, `rolling_machines`, `articulated_equipment` |

Alle 21 IDs besitzen aktuell **0 registrierte Reviews**. Das bedeutet nicht, dass nirgendwo Bildmaterial existiert; es bedeutet, dass im maßgeblichen Reviewregister keine dieser Freigaben eingetragen ist. `animation_support`, `mode_entry_scenes` und `static_environment` erhalten aufgrund ihres nicht aktiven Status keine zusätzliche Motion-Sichtpflicht aus dieser Schleife.

Die genauen Szenario-IDs und Pflichtprüfungen jeder Familie stehen vollständig im begleitenden Inventar. Beispiele sind `walk_run_stop`, `contact_and_weight`, `attack_guard_reaction`, `lod_transition`, `skin_deformation`, `mount_dismount` sowie die mechanischen Szenarien der Maschinenfamilien.

### 3.3 Aufnahme ist noch keine Freigabe

`tools/characters/capture_motion_quality.py`, **Zeile 168**, schreibt nach erfolgreichem Rendern ausdrücklich `captured_unreviewed`, `playback_fps=30` und `measured_fps=False`. Auch `prototype/tests/motion_quality_review.gd`, **Zeile 652**, kennzeichnet die Ausgabe als ungeprüfte Aufnahme.

Diese Desktopaufnahmen können für die inhaltliche Sichtprüfung genutzt werden. Ihre Wiedergaberate belegt keine Android-Bildrate. Die vorhandene generische Batchbildung ist außerdem kein Beweis, dass für jede neue Familie bereits ein fachlich passender Aufnahmeadapter und sämtliche verlangten Szenarien fertig vorliegen.

## 4. Sechs fehlende vollständige Familienmessproduzenten

Der zentrale Dispatcher `prototype/tests/motion_quality_measurement.gd`, **Zeile 694**, bedient acht Personenfamilien und zusätzlich `battle_rigs`, **Zeile 696**. Hinzu kommen zwei Ausrüstungsfamilien aus `motion_equipment_measurement.gd`, **Zeile 160**, sowie vier Weltfamilien aus `motion_world_measurement.gd`, **Zeile 158** und **Zeile 170**. Das ergibt 15 vorhandene Familienzweige; deren Vorhandensein ist keine Akzeptanzbehauptung.

Für die folgenden sechs aktiven IDs erzeugt diese Kette derzeit keine vollständige Familienmessausgabe:

| ID / Vertragsstelle | Registrierte Ziele | Erforderlicher Familiennachweis |
|---|---|---|
| `horse_and_other_animals`, Zeile 954 | `prototype/assets/horse/valdora_horse_rig.glb` | `species_gaits`, `hoof_paw_contact`, `turn_stop`, `body_head_tail`, `skin_deformation`. Die Rohclips werden bereits gelesen; ein vollständiger tatsächlicher Produktionsfamilienlauf fehlt. |
| `mounted_units`, Zeile 975 | Prozedurales Subjekt `family:mounted_units` | `mount_dismount`, `seat_stability`, `reins_and_stirrups`, `horse_rider_phase`, `contact_and_weight`. |
| `rolling_machines`, Zeile 994 | `prototype/assets/world/waystation/cart.glb`, `cart_wheel.glb`, `grain_load.glb` im selben Verzeichnis | `rolling_contact`, `push_pull`, `turn_stop`, `axle_ground`, `load_inertia`. |
| `articulated_equipment`, Zeile 1018 | `prototype/assets/architecture/village_well.glb` | `mechanical_joint_limits`, `moving_parts`, `clearance`, `inertia`, `synchronized_operator`. |
| `held_story_objects`, Zeile 1039 | Unter `prototype/assets/legio/`: `cup_julia.glb`, `cup_player.glb`, `cup_silvanus.glb`, `gate_letter.glb`, `neighbour_basket.glb`, `sextus_tablet.glb`, `transport_amphora.glb`, `water_pitcher.glb` | `grip_socket`, `carry_pickup_place`, `clearance`, `lod_transition`. |
| `character_core_adapters`, Zeile 1069 | Unter `prototype/scenes/character_core/`: `equipment_character.tscn`, `imperathen_character.tscn`, `phase1_review.tscn` | `world_displacement`, `collision`, `walk_run_stop`, `terrain_ik`, `equipment_transition`. |

Der Validator meldet fehlende Produzentenausgaben in `family_sample_errors()`, **Zeile 1102**. Anschließend prüft er die vollständigen tatsächlichen Subjekte, den 60-Hz-Messtakt und die geforderten Szenarien, **Zeile 1111**, sowie vollständige Subjekt-/Szenarioabdeckung, **Zeile 1149**. Jede Profilmetrik muss je Subjekt gemessen sein, **Zeile 1153**. Figuren und Tiere benötigen zusätzlich tatsächliche Produktionsrig-Proben, **Zeile 1158**.

Vorhandene Einzeltests wie `horse_rig`, `mount_controller`, `i01_flow`, `character_phase1` oder `character_phase2` sind erforderlich, ersetzen aber diese Familienausgaben nicht. Ebenso sind Meshy-Core-Messungen unter `meshy_people` kein Ersatz für die separat registrierten Szenen unter `character_core_adapters`.

**60 Hz ist hier der Mess-/Simulationstakt, keine nachgewiesene Fold7-Bildrate.** Diese sechs Lücken sind technische Implementierungs- und Messaufgaben. Bei einzelnen Familien können darüber hinaus echte Bewegungsfunktionen fehlen, etwa die ausdrücklich noch offene Aufsitzbewegung; ein Messadapter allein würde eine solche Funktionslücke nicht beheben.

## 5. Vollständige Einordnung der offenen Vertragseinträge

Der Vertrag enthält 16 Einträge über 14 Familien. Alle werden in `tools/motion_quality_gate.py`, **Zeile 1258**, als Blocker gewertet, bis ihre belegte Erledigung im finalen Vertrag berücksichtigt ist.

| Familie | Zeile(n) der offenen Einträge | Art der offenen Anforderung |
|---|---|---|
| `marcus` | 64 | Unabhängige Sichtabnahme aller vier LODs und physisches Fold7. |
| `civil_youth` | 123 | Dokumentierter sichtbarer Oberflächenfehler an rechtem Ellbogen/Handgelenk. Aktuelle Behebung visuell nachweisen. Der Eintrag allein beweist nicht, dass eine zwischenzeitliche Reparatur wirkungslos war. |
| `meshy_people` | 475, 476 | Kontakt-/Übergangsabnahme und vollständige Abdeckung der zusätzlichen 20 Originalderivate über ihre tatsächlichen Produktionsadapter; bestehende Owner-/Phase-Tests genügen nicht. |
| `distant_ranks` | 547 | Gemessener Kontakt, Phase, Reaktion und Sichtabnahme bei tatsächlicher Entfernung. |
| `regional_workers` | 570 | Vollständige Aufgaben-/Kontaktabnahme jedes registrierten Arbeiters. |
| `meshy_gear` | 651 | Die zusätzlichen 25 Ausrüstungsderivate benötigen eigene GearVisuals-/EquipmentComponent-Messungen. Der vorhandene Ausrüstungsproduzent konfiguriert ausdrücklich nur Signifer und germanischen Axtkämpfer. |
| `village_navigation` | 679, 680 | Eigene Kontakt-, Kollisions-, Weg- und Übergangsmessungen für Stadtbewohner und gestreamte Erwachsene. Identitäts-/Anzahltests ersetzen die Trajektorienmessung nicht. |
| `raid_motion` | 706 | Dokumentierte Überschreitungen der Schritt-/Übergangsgrenze und quellgebundene Sichtabnahme. |
| `horse_and_other_animals` | 971 | Übergänge, Terrainkontakt und nahe Deformationsabnahme für die vorhandenen Pferdeclips. |
| `mounted_units` | 990 | Tatsächliche Aufsitzbewegung, Hand-Zügel-Kontakt und Hangabnahme. |
| `rolling_machines` | 1014 | Rollweg-, Boden-, Achsen- und Geschwindigkeitsmessungen sowie Sichtprüfung. |
| `articulated_equipment` | 1035 | Gelenke, Limits, Bedienerkontakt, Clearance, Geschwindigkeit sowie Sichtprüfung der bewegten Brunnenbauteile. |
| `held_story_objects` | 1065 | Vollständige 60-Hz-Bindungs-, Clearance- und Übergangsmessungen sowie Sichtprüfung der Produktionspfade. |
| `character_core_adapters` | 1089 | Eigene quellgebundene Weltbewegungs-, Kontakt- und Übergangsmessungen sowie Sichtprüfung der Core-Szenen. |

Diese Liste ist eine verbindliche offene Vertragsliste, keine Behauptung, dass jede dort genannte Funktion vollständig unimplementiert sei. Bereits nachgewiesene Reparaturen sind gegen den finalen Stand zu prüfen. Einträge dürfen nicht allein zur Freigabe gelöscht werden.

Die übrigen sieben aktiven Familien besitzen keine `open_requirements`, benötigen aber weiterhin ihre vorgeschriebenen Messungen und Sichtfreigaben. Die gegenwärtige Lage lässt sich deshalb nicht auf einen einzigen noch ausstehenden Handytest reduzieren.

## 6. Warum Recorder-PASS und Suite-PASS noch keine APK-Freigabe sind

Die Trennung ist tatsächlich implementiert:

1. `tools/check_prototype.py`, **Zeile 269**, bewertet die Gruppe `motion_measurement` anhand des Markers `MOTION_MEASURED` und des üblichen Prozess-/Fehlerstatus.
2. `prototype/tests/motion_quality_measurement.gd`, **Zeile 707**, beendet den Recorder bei leerer `fatal`-Liste mit Exit 0. Die Ausgabe in **Zeile 706** erklärt die numerische Akzeptanz ausdrücklich für getrennt. Ein vollständiger Dispatcher-Durchlauf kann somit technisch beendet sein, obwohl die nachgelagerten Familienanforderungen nicht erfüllt sind.
3. `tools/motion_quality_gate.py`, Funktion `evaluate()`, **Zeile 1185**, prüft danach passende Enginebelege, aktuelle Quellen, vollständige Messausgaben, numerische Grenzwerte, offene Anforderungen und Sichtfreigaben.
4. Das vollständige Messdokument muss `complete == true` sein, **Zeile 1208**. Diagnostische Teilmengen reichen nicht. Die Rohassetmenge muss den aktiven Rigressourcen entsprechen, **Zeile 1224**.
5. `require_export()`, **Zeile 1280**, verlangt `motion-gate.json`, bewertet den aktuellen Stand erneut und verweigert den normalen APK-Export, wenn das Ergebnis nicht identisch und erfolgreich ist, **Zeile 1288**.
6. `tools/build_android_prototype.py`, **Zeile 337**, wählt für den normalen Bau genau diese strenge Prüfung. Der getrennte QA-Snapshot-Pfad wird in `tools/android_test_snapshot_evidence.py`, **Zeile 67**, als `functional_test_snapshot_only` und `release_approved: False` bezeichnet.

Die zulässigen numerischen Profile stehen in `RIG_LIMITS` und `FAMILY_LIMITS` des Validators. Beispiele sind 0,015 m menschlicher Stützschlupf, 0,01 m Sohlenpenetration, 0,06 m Übergangspositionssprung und 20° Übergangsrotation. Fehlende oder nicht endliche Werte sind Fehler; fehlend wird nicht zu null. Aggregierte Werte werden gegen die tatsächlichen Einzelmessungen rekonstruiert.

Aus dem hier geprüften Quellstand folgen bereits die fehlenden 21 Reviewzuordnungen und 16 offenen Vertragseinträge. Diese sind unabhängig davon, ob eine technische Suite später alle ihre Gruppen erfolgreich beendet. Dieser Bericht behauptet keinen bereits abgeschlossenen 182/182-Lauf.

## 7. Reihenfolge für eine belastbare abschließende Freigabe

1. Fehlende Produktionsmessadapter und tatsächliche Bewegungsfehler im vorhandenen Autoritätsmodell beheben.
2. Erledigung offener Anforderungen anhand ihrer tatsächlichen Nachweise prüfen und den finalen Vertrag entsprechend versionieren; keine Grenzwertsenkung oder bloße Freigabemarkierung.
3. Vollständige technische Suite und vollständige Motionmessungen auf dem gemeinsamen finalen Quellenstand ausführen und numerisch prüfen.
4. Quellgebundene Bewegungssequenzen tatsächlich ansehen, sämtliche geforderten Szenarien abdecken und die Sichturteile dokumentieren. Die konkrete physische Marcus-Prüfung sowie erforderliche Gerätebelege separat erbringen.
5. Strenges Gate und Exportprüfung auf denselben finalen Bytes erfolgreich abschließen. Erst daraus folgt eine durch diesen Vertrag gedeckte normale APK-Freigabe.

Der Vertrag selbst gehört zum Quellfingerprint: `tools/motion_quality_gate.py`, **Zeile 357**. Eine Änderung der Messadapter oder der offenen Vertragseinträge verändert damit die Bindung der technischen Belege. Dagegen sind die separaten Reviewdatensätze bewusst aus dem Produktionsfingerprint ausgenommen, siehe **Zeile 340**. Eine spätere dokumentierte Sichtfreigabe kann deshalb hinzugefügt werden, ohne die geprüften Produktionsbytes allein dadurch zu verändern.

Keine der beschriebenen Prüfungen fordert neue Assets, einen zweiten Bewegungscontroller, abgesenkte Qualitätsgrenzen oder eine pauschale Nutzerbestätigung. Ob eine konkrete Reparatur erforderlich ist, ergibt sich aus den tatsächlich fehlschlagenden Nachweisen.

## 8. Geprüfte Datei-SHAs

Die folgenden SHA256-Werte binden die tatsächlichen Eingangsdateien dieses Berichts. Sie sind vor und nach seiner Erstellung identisch.

| Repositorypfad | SHA256 |
|---|---|
| `quality/motion_contract.json` | `16f1cf1e6d86fbd6d4229130fedcb24375dcb38987bb8a7815af584c1bfbb51c` |
| `quality/motion_reviews.json` | `0603210bd7c5fc38fb772183d2d0a3ff41e11d66031dbc9e70f59b5727ea2679` |
| `tools/motion_quality_gate.py` | `5855808c4be2801abc8881ea1471f323d3a1edbd9a174e1bf6cb75a96359c716` |
| `tools/check_prototype.py` | `be03b6be3662d85d91ba84ca5cc5e51e96d2ad3d3343f52c08a11166159d9e77` |
| `tools/build_android_prototype.py` | `5378c3819390fa7f40dcca67e79a21a214400a3467326b61123740bd7f82a3c9` |
| `tools/android_test_snapshot_evidence.py` | `13cd91c0ff9ce368cf559e6831f1fd6fc5ce6e5813161b531b1d41e7e8738e62` |
| `prototype/tests/motion_quality_measurement.gd` | `751af0b7a78859ed756e3e259c5be30ec65fba2ce4f1ee07362a8f7709bcf4b3` |
| `prototype/tests/motion_equipment_measurement.gd` | `b8327368f6617bf307891f8d5a9d13c05b7075767867c42a69b1459f593e09ac` |
| `prototype/tests/motion_world_measurement.gd` | `780d1916af4618d287f56fe6536835c6e0ddf3412d125046f4d9da6df5bcec66` |
| `prototype/tests/motion_quality_review.gd` | `20f4fc676530788b9896d464fc697b55222e2692254775aa872b754f4aed6df9` |
| `tools/characters/capture_motion_quality.py` | `83fb02bbc09730b1fea2b9fbe02de5ebc3fb9301967458e7982e2f372b848e84` |
| `tools/fold7_physical_qa.py` | `8ec819b852f3a58ed145775ec78ef57c13c9cbb2afd705ceaede200f418eace5` |
| `tools/render/fold7_render_bench.py` | `8b0a858d7088b585652686ecd733229d528e9f9922c20f86c187ddcd7af5e042` |
| `prototype/tests/fold7_graphics_policy_test.gd` | `773a9e4b116abca601b438df9ab5c66f97c80b5ae56a3a778b929c776046901e` |
| `.github/workflows/android-prototype.yml` | `e727601bb459142c6e72a300fa80411a003e3e3eb3f73fb6d8e2b541e81a04fc` |

## 9. Maschinenlesbare Ergänzung

`release-contract-inventory.json` enthält die verifizierten Zähler, alle 24 Familien mit Status, Vertragsposition, Ressourcenanzahl, Pflichtprüfungen, Sichtprüfungsszenarien, offenen Einträgen und Produzentenzuordnung. Es enthält außerdem die Eingangsdateihashes, Validierungsstellen, explizite Geräte-/Reviewgrenzen und den SHA256 dieses Berichts. `present_not_acceptance` bedeutet ausschließlich, dass ein Produzent vorhanden ist; daraus wird kein bestandener Lauf abgeleitet.
