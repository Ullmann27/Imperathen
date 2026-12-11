# Native Kamera- und I-01-Wasserprüfung · 01.12.2026

## Ergebnis und Umfang

Die wiederhergestellte adaptive Dialogkamera und der korrigierte Brunnenauftrag
sind auf dem gemeinsamen Recovery-Arbeitsstand nativ geprüft. Der vollständige
Hauptszenenlauf erreicht mit normalen Bewegungs- und Interaktionsbefehlen Marcus.
Der Gegenlauf mit den unveränderten vorherigen Main-/Props-Implementierungen
reproduziert die frühe Wasserbuchung als tatsächlichen Zustandsfehler.

| Lauf | Kontrollen / Fehler | Prozess und Engineausgabe | Originalbeleg |
|---|---:|---|---|
| Vollständiger I-01-Funktionstest mit Fix | 277 / 0 | Exit 0; keine SCRIPT-/Parse-/ERROR-Zeilen | `final/i01_flow.log` |
| Regulärer Weg mit `--bis-marcus` | 55 / 0 | Exit 0; keine SCRIPT-/Parse-/ERROR-Zeilen | `final/i01_playthrough.log` |
| Unveränderter Dialogkameratest | 140 / 0 | Exit 0; keine SCRIPT-/Parse-/ERROR-Zeilen | `final/companion_dialog_camera.log` |
| Identischer Funktionstest mit vorherigem Main/Props | 144 / 9 erwartete Sachfehler | Exit 1; keine SCRIPT-/Parse-/ERROR-Zeilen | `counterfactual/baseline-flow.log` |

Die drei grünen Schlussläufe verwenden denselben erfassten Satz aus **4.503
Dateien mit insgesamt 1.499.088.474 Bytes**. Vor und nach jedem Lauf sind sämtliche
erfassten Eingänge unverändert. Der Satz umfasst 3.852 Assets einschließlich
Importeinstellungen, 317 Skripte, 303 Testdateien, 9 Szenen, 20 Shader sowie
`project.godot` und `main.tscn`. UID-Dateien und Enginecaches sind nicht Bestandteil
dieser Bestandsliste. Der SHA256 des unkomprimierten gemeinsamen Eingangsmanifests
lautet `6e735e6c082e88368382b6449840d09829f4ce37e887e13d5a4fb201fb556d2e`.

Das ist eine fokussierte native Abnahme auf dem eingefrorenen Ressourcenstand
**vor** der anschließend koordinierten Vegetations-Impostoraufbereitung. Die
gemeinsame Produktionssuite erhält für den danach vollständigen Ressourcenstand
einen eigenen Nachweis. Hier werden weder gerenderte Bilder noch eine Android-
oder Gesamtfreigabe behauptet.

## Brunnen: Fehler, Änderung und Gegenprobe

Vor der Korrektur führt `Main._command` den autoritativen Kindheitsbefehl aus und
speichert seinen Erfolg, bevor `I01Props` die Brunnenaktion beginnt. Der native
Gegenlauf beobachtet bereits bei `action_clock = 0.0` und `animating = true`:

- `water = "jug"`, also den vollen Krug;
- `stage = "i01_pour"`, also schon den Rückweg zum Tisch;
- das einmal vorhandene Ereignis `I-01.water.well`.

Auch nach Abbruch und Fortsetzen bleibt dieser vorzeitig gebuchte Erfolg bestehen.
Das sind Zustandsmessungen aus der tatsächlichen Hauptszene. Der Gegenlauf scheitert
an den neuen Verhaltensprüfungen, ohne fehlende Methoden oder Parserfehler. Er endet
nach den Wasserwachen; die späteren Frühstücks- und Folgefilmprüfungen benötigen
einen intakten Wasserablauf. Deshalb unterscheiden sich seine 144 ausgeführten
Kontrollen von den 277 Kontrollen des vollständig grünen Laufs.

Main hält nun einen flüchtigen Brunnenauftrag, während die vorhandene Darstellung
und der vorhandene Spielercontroller die Aktion ausführen. `I01Props` meldet über
`jug_action_finished(action, completed)` ausschließlich Abschluss oder Abbruch.
Erst nach erfolgreichem physischem Abschluss reicht Main denselben bisherigen
Kindheitsbefehl an `WorldModel` weiter. `WorldModel` bleibt alleinige Missions- und
Speicherautorität; das Saveformat erhält keinen zusätzlichen Missionszustand.

Die Regression prüft Start ohne Wasserbuchung, zweiten Befehl, Frühstück während
der Aktion, Pause und Resume, Abbruch, wiederholte Abschlussmeldung, Speicherung
einer laufenden Aktion und Continue. `GameWorld.setup` verwirft die nicht gespeicherte
Darstellung über die bestehende Abbruchmethode. Im grünen Lauf bleibt der Krug in
diesen Fällen leer; nur der vollständige Abschluss erzeugt genau ein Wasserereignis.
Ein abgebrochener letzter Animationssample darf keinen nachfolgenden Erfolg melden.

Die Gegenprobe ersetzt exklusiv genau zwei Quelldateien. Alle anderen Eingänge,
einschließlich des neuen Funktionstests, bleiben identisch:

| Datei | Vorher | Wiederhergestellter Fix |
|---|---|---|
| `scripts/main.gd` | `51c7bb9daea1e0ee3373b5c1bf9df2b57365958793ebc68473d4f8a5bc2f80f6` | `8ce91cd935070a51f002ef335e32480213ce9d82b69e9aeb031aac5290f92bfc` |
| `scripts/world/village/i01_props.gd` | `9cc82601cbf372d6f025f33f5a6e33bf1e4950338746e535076cc05706bca9c9` | `c63e391a49654319f7b8b7898813c6436df6a59e978a7fc403672d8a3bd11228` |

Ein `finally`-Block stellt die zuvor gesicherten Fixbytes wieder her. Anschließend
wird der gesamte 4.503-Dateien-Satz mit dem grünen Funktionstest verglichen:
`source_restored = true` und `final_input_set_restored = true`. Die genaue Quittung
steht in `counterfactual/receipt.json`; `source-fixtures.tar.gz` enthält die vier
unveränderten Quelldateien. Es wurde kein importierter Cache kopiert oder manuell
bearbeitet und keine UID erzeugt oder umgeschrieben.

## Tatsächlicher vollständiger Weg

`i01_playthrough_test.gd` verwendet die vollständige Produktionshauptszene. Der
Junge läuft durch die vorhandenen Kollisionskörper mit dem regulären `move_axis`-
Eingang und interagiert über die Spiel-UI. Die Filmzeit läuft wie im bestehenden
Test beschleunigt; die Wasserhandlung und die Bewegung laufen in den regulären
60-Hz-Spielschritten. Der Funktionstest verwendet dagegen ausdrücklich
Fixtureplatzierungen zwischen den Aufgabenpunkten; er ist kein Zeitnachweis für
den Fußweg.

Der vollständige Weg misst **101,0 Meter** reguläre Bewegung. Die Brunnenhandlung
benötigt **1.623 Spielticks beziehungsweise 27,05 Sekunden** und endet mit dem vollen
Krug sowie genau einem `I-01.water.well`-Ereignis. Es folgen der reale Frühstücksfilm,
die Übergabe `mission_transition_father_morning`, Speicherung und Wiederaufbau der
Hauptszene, Continue, der Besuch bei Aurelia und der Weg zu Marcus. Der beobachtete
Endzustand lautet:

```json
{"screen":"opening","sequence_id":"i03_vid_a","beat_id":"i03_a_coins","stage":"i03_marcus","water":"poured"}
```

`final/i01-playthrough-result.json` enthält das aus der Originalausgabe entnommene
RESULT mit tatsächlichen Screens, Sequenzen, Beats, Missionsstufen und Positionen
je Phase. An den Übergaben, nach Continue und bei Marcus sind Modellpfad, tatsächlich
instanziierter Szenenpfad, Raw-SHA256, LOD, sichtbare Skinmeshes und Bonezahl erfasst.
Bei Marcus sind der ursprüngliche zivile Spieler mit 35 Bones und Marcus mit 17
Bones sowie 13 sichtbaren Skinmeshes tatsächlich geladen. Julia und Silvanus nutzen
die vorhandenen versionierten Civilian-Körper. Die getrennten `frontier_parent_*`-
Anatomien sind laut Produktionsauswahl und `adult-parent-source-candidate.yml` ein
optionaler Kandidat; die verwendeten Originaldateien werden nicht umbenannt.

Die bisherigen Phasensummen berücksichtigen nun auch `interaction`. Optionales
`--capture-dir` erfasst bei echtem Grafikdisplay jeden fünften vorhandenen Spieltick
der vollständigen Wasserhandlung als `water/frame-%05d.png`, also 12 Bilder pro
simulierter Sekunde, und schreibt `i01-playthrough-result.json`. Es gibt keine zweite
Simulation für Bilder. Dieser lokale Lauf ist headless: `enabled = false`,
`frames = 0`, `fps = 0`. Der Grafikzweig benötigt einen separaten tatsächlichen
Framebufferlauf; hier wurden keine Bilder erzeugt.

## Adaptive Dialogkamera

Der übernommene Stand enthielt die feste 14-%-Komposition. Die spätere adaptive
Variante wurde anhand des zuvor geprüften Algorithmus **neu rekonstruiert**; die
historischen vollständigen Dateibytes waren im Recovery-Checkout nicht verfügbar.
Die vorherige Teilfunktion, der rekonstruierte Teil und der genaue Patch stehen
unter `reconstruction/`. Der nativ geprüfte gemeinsame `game_world.gd` hat SHA256
`48f7e84699d0282058a563074ae71e1ff23f18e5b068f570b03213cfb0970884`.

Nach der bestehenden Kollisionsplatzierung wird nur der lokale Blickzielpunkt
berechnet. Ausgangspunkt ist die echte Augenlinie bei 16 % Bildhöhe. Der aktuelle
`Spine`-Bone und die tatsächliche Camera3D-Projektion erlauben eine Anpassung bis
höchstens 12 %, um den Oberkörperbereich über dem echten Dialogpanel zu halten.
FOV, Orbit, Figurenpose und die bestehende Fokusfreigabe erhalten ihre bisherigen
Zuständigkeiten. Ohne gültigen Spine bleibt die 16-%-Komposition bestehen.

Der originale 140er-Test bleibt bytegleich:
`e49cfa88a2368bb4fa72c9597fe82dba39b75efa05343fc8b2ae9e3bccc1ea60`.
Er verwendet die vollständigen Produktionsklassen mit kleinen `_ready`-Fixtures
anstelle der Dorfkulisse, echte importierte Figuren, native Physik und reale
Dialog-Control-Rechtecke. Es werden keine Produktionsmethoden extrahiert oder
deren Formeln im Test dupliziert. Neben Frustum und 4-%-Bildeinzug prüft er den
tatsächlichen Dialogweg und die Freigabe der Nutzerkamera.

Im engen Portraitfall liegt der Augenanker bei y = 358,3198 Pixeln und der
Rumpf-Referenzpunkt bei y = 1.166,061 Pixeln; das reale Panel beginnt bei
y = 1.250,387 Pixeln. Der Referenzpunkt ist `CompanionRoot + UP * 0.95`, kein
Chest-Bone und kein Nachweis der gesamten sichtbaren Rumpfhaut. Diese numerische
Projektion ersetzt keine Bild- oder Geräteabnahme.

## Frühere Läufe und Dateibindung

`preliminary/` erhält die ursprünglichen Zwischenbelege unverändert. Dazu gehören
41 grüne Wasser-/Bewegungskontrollen einschließlich fehlendem Brunnen im letzten
Sample, 57 Kollisions- und 52 Schulterkontrollen. Der erste 140er war bereits grün,
während sich zwei unabhängige I-00/Director-Dateien änderten; deshalb wurde der
140er auf dem eingefrorenen Stand erneut ausgeführt. Der erste volle Funktionstest
hatte trotz 277 bestandener Assertions zwei fehlende Workplace-Bakes und galt nicht
als saubere Gesamtabnahme. Die beiden Playthrough-Vorläufe dokumentieren zunächst
einen behobenen Typinferenzfehler im neuen Test und danach dessen zu enge neue
Annahme über den optionalen Elternkandidaten. Diese Ausgaben werden nicht als
abschließende Prüfergebnisse verwendet.

Die Laufquittungen sind Originalbytes. Die darin benannten Eingangsmanifeste sind
hier verlustfrei als gleichnamige `.json.gz` gespeichert. Nach Dekompression gilt
der in der Quittung enthaltene SHA256. `evidence.json` ordnet Umfang, Quellen und
Grenzen zu; `SHA256SUMS` bindet alle Dateien dieses Nachweispakets. Originale GLBs,
Texturen und importierte Enginecaches werden nicht in dieses Paket dupliziert.
