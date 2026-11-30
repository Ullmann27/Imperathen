# CharacterCore UpperBody: begrenzter Reparaturvorschlag

**Status: Vorschlag außerhalb des eingefrorenen Checkouts. Nicht mit Godot kompiliert, nicht ausgeführt, nicht integriert.**

Der Produktionsvorschlag betrifft genau eine bestehende Laufzeitdatei. Er erhält die originale ausgehende UpperBody-Animation während einer nativen Überblendung und startet den Zielclip mit zurückgesetzter eigener Timeline. Die zugehörige Regression ist vollständig implementiert und prüft tatsächliche Engine-Zeiten und ausgewertete Posen; für diesen Vorschlag gibt es noch keinen Laufbeleg.

## Genaue Basis und Ursachenbeleg

- Lokaler eingefrorener Commit: `9eec9d9a05191fee65881306d1ff0853911ba3da`.
- Zugehöriger veröffentlichter GitLab-Stand laut Integrator: `f63fec7e14ee73ae656d6b585795e4df6bbb094f`.
- Basisdatei `prototype/scripts/character_core/locomotion_graph.gd`: SHA256 `d7b5ba9bb9be1a2d075d0735644790c31faeee7f6e24295e070e154d08ce01c8`.
- Vergleichsbelege: `../core-root-cause-audit/raw-glb-calibration.json`, `audit-evidence.json`, `read_glb_motion.py`, `CHARACTER_CORE_CONTACT_CAUSES_20261130.md`; ursprünglicher nativer Lauf: `../additional-native.json` und `../additional-native-receipt.json`.

Die unmittelbare Auswertung des gebundenen originalen Gladiator-Modells ergibt beim Wechsel Work-Ende → Block-Ende 0,3095731754 m an Hand_L und 36,48023388° an Forearm_L. Der native Lauf liefert an denselben Knochen 0,3095731139 m und 36,48024526° bei unveränderter physischer Rootposition. Block-Ende → Attack-Ende zeigt denselben Befund, Attack-Ende → Hit-Ende keinen Positionswechsel. Die ursprüngliche GLB ist durch SHA256 `85dc66b0f0162955d8d17e90f6c8722697e10bca1fa7495eaf27d5f09cb47123` gebunden.

Diese Übereinstimmung belegt die Endposenursache sehr stark. Die direkte native Upper-Timeline wurde im alten Lauf nicht aufgezeichnet. Deshalb enthält die neue Regression ausdrücklich den noch fehlenden direkten Zeitnachweis. Der aktuelle Setter überschreibt außerdem den einzigen sichtbaren Clipknoten bei nahezu voller Layergewichtung; `clear_upper_body()` und ein anschließender Setter im selben Tick bewirken dazwischen keinen Engine-Schritt. Ein alleiniger Zeitreset würde den fehlenden Übergang zwischen den tatsächlichen Posen nicht beheben.

## Dateien

| Datei | Zweck |
|---|---|
| `production.patch` | Vollständiger Patch ausschließlich für die bestehende Laufzeitdatei |
| `observation.patch` | Erhalt der realen Upper-Loop-Beobachtung nach der nativen Knotenänderung |
| `regression.patch` | Neuer vollständiger nativer Regressionstest |
| `complete.patch` | Alle drei Änderungen gemeinsam, gegen die genannte Basis |
| `baseline/` | Exakte Kopien der zwei vorhandenen Ausgangsdateien |
| `proposed/` | Vollständige vorgeschlagene Dateien mit ihren Repositorypfaden |
| `source-manifest.json` | Basis-, Vorschlags- und Patchhashes; ausdrücklich kein Engine-Receipt |
| `offline-review.json` | Gesicherte unabhängige Quellprüfung der Intent-Semantik und der nativen Regression; keine Laufzeitprüfung |

## Produktionsänderung

`UpperClip` bleibt innerhalb desselben vorhandenen AnimationTree. Sein einzelner veränderlicher AnimationNodeAnimation wird durch eine kleine native AnimationNodeStateMachine mit zwei AnimationNodeAnimation-Zuständen ersetzt. Die bestehenden öffentlichen CharacterCore-Methoden bleiben gleich. Base-Lokomotion, physische Körperbewegung, native IK, originaler Spine-Filter, äußerer UpperBody-Blend und Originalclips bleiben erhalten.

Beide gerichteten Zustandsübergänge verwenden `SWITCH_MODE_IMMEDIATE`, `reset=true`, `ADVANCE_MODE_ENABLED` und eine native Überblendung von 0,14 s. Der Zielclip behält die tatsächliche Länge und Loop-Eigenschaft der importierten Animation. Godot übernimmt dessen Zurücksetzen beim Übergang. Es gibt keinen zweiten AnimationPlayer, keine zusätzliche Uhr, keine manuellen Knochenposen, keine direkte Schreiboperation auf native Zeitparameter und keine Änderung der Originalmodelle.

Ein neuer Intent wird unmittelbar vor dem einzigen vorhandenen `AnimationTree.advance(delta)` veröffentlicht. Der andere Clipknoten wird erst beschrieben, wenn `get_fading_from_node()` keinen beitragenden Ausgangszustand mehr meldet. Dadurch bleibt eine bereits laufende Überblendung vollständig erhalten. Neue Intents währenddessen werden auf den letzten gewünschten Clip zusammengefasst. Bei fortlaufenden nativen Ticks ist die zusätzliche Wartezeit auf den Rest der aktuellen 0,14-s-Überblendung und höchstens einen Veröffentlichungstick begrenzt. Das ist eine bewusst dokumentierte Intent-Semantik, keine Ereigniswarteschlange und keine Änderung von Treffer- oder Equipment-Markern.

### Öffentliche Aufrufsemantik

| Aufrufe | Beabsichtigtes Verhalten |
|---|---|
| Neuer Clip bei belegtem Layer | Eigene Zielzeit ab Anfang, ursprünglicher Quellclip bleibt bis zum Ende der echten Überblendung erhalten |
| Derselbe positive Setter in jedem Tick | Hält den Intent und passt gegebenenfalls das Gewicht an; kein fortlaufender Zeitreset |
| `clear_upper_body(); set_upper_body_clip(same_clip, weight)` | Explizite neue Aktivierung desselben Clips; Neustart über den anderen nativen Zustand, auch bei noch sichtbarem vorherigen Layer |
| Weitere Aktivierung während einer Überblendung | Wartet auf deren tatsächliches Ende; zuletzt angeforderter Intent gewinnt |
| Anderen Intent anfordern, dann den noch aktiven Clip erneut halten | Verwirft den noch nicht angewendeten Wechsel, ohne den aktiven Clip zurückzusetzen |
| `clear_upper_body()` während eines wartenden Intents | Verwirft den wartenden Intent; bestehender äußerer Blend fährt weiter gegen null |
| Endlicher Wert ≤ 0 | Gleiche Clear-Semantik |
| Fehlender Clip oder nicht endlicher Gewichtswert | Rückgabe `false`, kein gültiger Intent und keine Timeline wird verändert |

Die explizite Reaktivierung bleibt auch dann vorgemerkt, wenn vor ihrer Anwendung weitere gültige Intents zusammengefasst werden. Ein laufender gleicher Halteaufruf löscht diese vorgemerkte Reaktivierung nicht.

## Bestehende Messung bleibt angeschlossen

`prototype/tests/motion_core_loops.gd` erkannte bisher nur einen direkten AnimationNodeAnimation unter `UpperClip`. Die separate Beobachteranpassung liest sowohl diese alte Form als auch die tatsächlichen aktuellen und ausblendenden Zustände des neuen nativen UpperClip-Graphen. Jeder neu gestartete native Zustand erhält eine eigene Beobachtung; ein absichtlicher Neustart wird damit nicht als Loop-Wrap ausgegeben.

Die vorhandene Vier-Pose-/60-Hz-Sekantenmessung und sämtliche Grenzwerte bleiben erhalten. Endet eine ausgehende Beteiligung unmittelbar nach einem beobachteten Wrap, wird dessen vierte tatsächlich ausgewertete Rig-Pose weiterhin aufgezeichnet. Das Receipt kennzeichnet für alle vier Posen ausdrücklich `source_contributing`; es wird keine weiterlaufende Quelle erfunden. Anschließend wird nur die veraltete Streamhistorie verworfen. Fehlende native Zeitparameter bleiben Fehler. Die vorhandene direkte Originalclip-Prüfung bleibt bestehen.

## Vollständige, noch nicht ausgeführte Regression

`prototype/tests/core_upper_transition_test.gd` verwendet den bestehenden MeshyCore-Adapter, die originalen importierten GLBs, die reale CharacterBody-Kapsel, einen realen Boden und die vorhandenen nativen Modifikatoren. Der automatische Charaktertick wird ausgeschaltet; pro echtem 60-Hz-Physikframe ruft die Prüfung genau den bereits vorhandenen öffentlichen externen Tick auf. Posen werden erst im Signal `Skeleton3D.skeleton_updated` aufgezeichnet. Es gibt keine Bone- oder Clipmanipulation durch die Fixture.

Standardumfang ist Gladiator LOD0; `--all-lods` wiederholt die Fälle für Gladiator, Mail Soldier und Segmentata mit je vier LODs. Der Test zeichnet den genauen GLB-Pfad, SHA256, Laufzeitquellhash, die native Engineversion, jeden Clock-/Fade-Sample und jede tatsächlich ausgewertete Knochenpose auf.

Geprüft werden insbesondere:

1. Work läuft zunächst bis zum tatsächlich beobachteten originalen Clipende bei vollständig belegtem Layer.
2. Work → Block → Attack → Hit: Zielzeit im ersten nativen Sample zwischen 0 und 1/60 s; ausgehende Originalzeit bleibt erhalten; native Überblendung ist wirklich aktiv; äußerer Layer bleibt belegt.
3. Die erste ausgewertete Pose nach dem Kommando hält dieselben 0,06 m und 20° ein. Über das Intervall bleiben die bestehenden 12 m/s und 2400°/s maßgeblich. Echte Upper-Posenbewegung muss die bestehende Frozen-Prüfung erfüllen: mindestens 0,003 m oder 1°.
4. `clear` + derselbe Hit im selben Tick startet den bereits beendeten Clip erneut mit einer echten Überblendung.
5. Wiederholte Attack-Haltekommandos lassen native Zustandszeit und tatsächliche Pose weiterlaufen und erreichen das originale Clipende.
6. Rasch folgende Work/Block/Hit-Intents überschreiben keinen beitragenden Knoten. Der letzte Intent beginnt erst nach dem nachgewiesenen vorherigen Fade-Ende und startet bei null.
7. Clear löscht einen wartenden Auftrag; Rückkehr zum noch aktiven Intent vermeidet einen unnötigen Neustart; fehlende Clips, NaN und Inf verändern einen laufenden gültigen Intent nicht; null Gewicht erhält die vorhandene Ausblendung.

### Später notwendige Ausführung

Erst nach Freigabe des Enginefensters und in einem ausdrücklich ausgewählten Reparaturstand:

```bash
git apply --check /home/agent/imperathen_checks_20261130/motion/core-fix-proposal/complete.patch
git apply /home/agent/imperathen_checks_20261130/motion/core-fix-proposal/complete.patch
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --fixed-fps 60 --script res://tests/core_upper_transition_test.gd -- --receipt=/home/agent/imperathen_checks_20261130/motion/core-fix-proposal/native-gladiator0.json
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --fixed-fps 60 --script res://tests/core_upper_transition_test.gd -- --all-lods --receipt=/home/agent/imperathen_checks_20261130/motion/core-fix-proposal/native-all12.json
```

Die Befehle sind eine spätere Verifikationsanleitung und wurden hier nicht ausgeführt. Der eingefrorene gemeinsame Checkout darf für diesen Vorschlag nicht verändert werden. Ein erster Parserfehler oder fehlgeschlagener nativer Nachweis ist eine offene Reparaturaufgabe und kein Anlass zur Lockerung der Assertions.

Anschließend sind die vorhandenen `character_core_phase1_test.gd`, `character_equipment_phase2_test.gd`, `meshy_character_core_test.gd` sowie die vollständigen tatsächlichen Core-Motion-Messungen mit identischen Qualitätsgrenzen notwendig. Besonders der Equipment-Markerpfad und tatsächliche Fuß-/Hüftbewegung müssen unverändert geprüft werden. Reale Rendersequenzen von Work → Block → Attack → Hit sollen auf Gladiator LOD0 und den weiteren beiden Originalfamilien angesehen werden. Vor einem Reparatur-PR müssen der Architekturindex und die zentrale Prüfregistrierung gegen den dann aktuellen Stand geprüft beziehungsweise ergänzt werden; der Vorschlag ändert die gemeinsame Runnerliste noch nicht.

## Begrenzung und getrennte offene Ursachen

Die 0,14 s sind ein begründeter Implementierungskandidat innerhalb der vorhandenen kurzen Blendzeiten; sie sind noch keine gemessene visuelle Freigabe. Die Regression kann weitere Grenzverstöße oder versionsspezifische native Details zeigen. Die Umsetzung benötigt keine Assetbearbeitung und ist deshalb als kleiner einzelner Reparaturcommit machbar, sobald die gezielten nativen Nachweise vorliegen.

Die bereits gemessene Gang-/Standphasenkalibrierung, der kontinuierliche Fußschlupf, die bestehenden Tribal-Shoot-/Death-Abweichungen und die Owner-Todesdurchdringung werden durch diesen Vorschlag nicht behoben. Ein grüner UpperBody-Test ist keine Familien-, Gesamt-CI-, Geräte- oder APK-Freigabe. Die Originalclip-Pflichten, die vorherigen roten Receipts und deren Quellbindungen bleiben erhalten.

## Dokumentierte Offline-Prüfung

- **Godot Architect, simuliert:** vorhandener AnimationTree und CharacterCore bleiben einzige Bewegungsautorität; zwei native Upper-Zustände, unveränderter äußerer Spine-Filter, unveränderte öffentliche Methoden.
- **Bug-Hunter/QA, simuliert:** explizite Reaktivierung, gehaltene Intents, laufende Fades, rasche Nachfolger und fehlerhafte Eingaben im Test abgedeckt. Tatsächliche native Compile-/Runtime-Ausführung ist noch ausstehend.
- **Lead Integrator, simuliert:** Vorschlag separat, Basis- und Vorschlagshashes im Manifest; vollständiger Diff liegt vor. Keine Integration und kein Engine-PASS dieses Vorschlags behauptet.

Zusätzlich hat `source_integration_audit` den Vorschlag unabhängig und ausschließlich lesend geprüft. Es wurde kein konkreter Semantikblocker bei Same-Clip-Reaktivierung, wiederholten Holds, laufenden Überblendungen, zuletzt gewünschtem Intent, Rückkehr zum aktuellen Clip und Cancel gefunden. Der Review bestätigt, dass der neue Test tatsächliche native Start-/Fadezeiten und nach `skeleton_updated` ausgewertete Posen beobachtet. Auch diese unabhängige Quellprüfung ist kein Parser- oder Runtime-PASS. Der genaue Umfang und die geprüften Dateihashes stehen in `offline-review.json`.

## Native API-Referenzen

Die Godot-4.7-Dokumentation beschreibt `SWITCH_MODE_IMMEDIATE` als Wechsel zum Anfang des Zielzustands; `reset=true` setzt dessen Animation zurück, `xfade_time` bestimmt die native Übergangszeit. `get_current_node()` benennt bereits ab Fade-Beginn das Ziel; der ausgehende Zustand und dessen Zeit sind separat lesbar. Deshalb wird die sichere Wiederverwendung eines Knotens anhand des tatsächlichen ausgehenden Zustands entschieden.

- [AnimationNodeStateMachineTransition, Godot 4.7](https://docs.godotengine.org/en/4.7/classes/class_animationnodestatemachinetransition.html)
- [AnimationNodeStateMachinePlayback, Godot 4.7](https://docs.godotengine.org/en/4.7/classes/class_animationnodestatemachineplayback.html)

Diese API-Referenzen ersetzen nicht die ausstehende Ausführung mit der vorhandenen Godot-4.7.2-Binärdatei.

## Versionierte Ablage der unveränderten Patches

Die Patchdateien liegen in dieser dauerhaften Kopie verlustfrei
komprimiert als `*.patch.gz` vor. `PATCH_ENCODING.json` bindet die
komprimierten und ursprünglichen Bytes. Die Original-Patchhashes im
Quellmanifest bleiben gültig; nach `gzip -dk complete.patch.gz` ist der
ursprüngliche Patch wieder direkt verfügbar. Das Entpacken oder
Anwenden ist weiterhin kein Beleg einer erfolgreichen Engineprüfung.
Die lokale Basis `9eec9d9a05191fee65881306d1ff0853911ba3da` ist im
GitLab-Quellbaum von `f63fec7e14ee73ae656d6b585795e4df6bbb094f` vollständig
bytegleich repräsentiert; der vollständige Baumabgleich ist dokumentiert.
