# AETERNA EVOLUTION – I-01 Wasserholen

Stand: 30. November 2026. Vergleichsquelle: `bd4b711560ca798d6163f2f30682d41ebef2606a`, der ausgelieferte Kandidat `0.8.0-cloud-20261130.4`.

## Befund und Geschichte

Die bisherige Domain erlaubte `i01_well` in einem Radius von 2,2 m um den Brunnen. Die Präsentation sperrte zwar Bewegungsinput, richtete den Spieler aber weder am realen Windenstand aus noch führte sie ihn dorthin. Die Hand-IK zielte unabhängig vom tatsächlichen Spielerstandpunkt auf die feste Kurbel. Damit waren unerreichbare Kontakte aus mehreren zulässigen Interaktionsrichtungen möglich. Der Körper konnte außerdem auf der vom Spieler abgewandten Brunnenseite stehen.

Das Originalmodell aus `tools/art/build_architecture.py` hatte einen Steinaußendurchmesser von 2,16 m, einen 1,05 m hohen Rand und einen Kurbelkreis von 1,36 bis 2,12 m Höhe. Im tatsächlich importierten `hero_meshy_italia_civil_0.glb` wurden bei einer auf dem Boden stehenden Figur ungefähr 1,144 m Schulterhöhe sowie 0,2329 m Oberarm und 0,2024 m Unterarm gemessen. Diese Geometrie lässt sich durch unveränderte Kinderarme nicht bedienen. Der ursprünglich verwendete Hero-Fallback zeigte denselben grundsätzlichen Fehler; die Entscheidung wurde anschließend am Originalrig verifiziert.

Die Quellgeschichte bleibt erhalten: I-01 „Die drei Becher“ ist der Morgen im Familienhaus mit Julia und Silvanus; der Spieler holt den bestehenden Familienkrug, bedient den Hofbrunnen und kehrt zum Tisch zurück. Der Freund Marcus ist ein eigener Charakter. In Band I, I-03 „Marcus kennt eine Abkürzung“, sind Gassen, Brunnen und Markt vorgesehen. Der pauschale Spielerbefund „Junge am Brunnen“ ist deshalb ohne zusätzlichen Bild- oder Laufzeitbeleg nicht eindeutig einer der beiden Figuren zuzuordnen. Diese Wasseränderung ist keine Behauptung, den separaten Marcus-Sichtbarkeitsbefund erledigt zu haben.

## Umsetzung

`i01_water_motion.gd` kalibriert die vorhandenen Brunnenmeshes einmal bei ihrer Instanziierung. Meshes, Materialien und Ressourcenidentität bleiben erhalten. Ring und Kollision verwenden dieselben Produktionsmaße:

| Bauteil | Produktionsmaß nach Kalibrierung |
|---|---:|
| Steinaußendurchmesser | 1,1448 m |
| Randhöhe | 0,62 m |
| Höchster Dachziegel | ungefähr 2,449 m |
| Windenachse | 1,30 m |
| Kurbelradius | 0,16 m |
| Kurbelhandhöhe | 1,14 bis 1,46 m |
| Eimer | Originalvolumen, Originalgriffgröße |
| Krug | Unverändertes Originalmodell |

Die Kalibrierung verkleinert den Eimer nicht. Seine Hülle passt mit gemessenen 37,367 mm radialem Freigang durch die engste innere Ringöffnung. Beim seitlichen Bergen liegt sein Boden bereits über dem Steinrand. Der Krug steht während der Bedienung auf dem Rand. Der Wasserstrahl beginnt an der tatsächlichen Kippkante des Eimers, nicht in der Mitte der Eimeröffnung.

`i01_props.gd` fordert nur Richtung, Geschwindigkeit und Ausrichtung an. `GameWorld._move_player()` bleibt die einzige Bewegungshoheit und ruft weiterhin genau einmal `move_and_slide()` je Bewegungsschritt auf. Der Spieler geht um den Ring an den Krug-/Bergeplatz und anschließend zwischen diesem Platz und dem weiter außen liegenden Kurbelplatz. Der Abstand zum Ziel wird auf 6 mm eingegrenzt, bevor ein fester Griff beginnt. Keine Figurenposition wird dafür direkt gesetzt. Der begrenzte Annäherungszeitraum bricht eine blockierte Präsentation mit einem messbaren Fehler ab und gibt die Steuerung frei.

Die 15,2 s lange Objekt- und Handchoreografie wartet zusätzlich auf die realen Geh- und Ausrichtungsphasen:

1. Krug auf dem Rand abstellen und loslassen.
2. Zum Kurbelplatz gehen, ausrichten und die Kurbel greifen.
3. Eimer tatsächlich bis unter die vorhandene Wasseroberfläche absenken.
4. Fülldauer mit stetig wachsendem Wasserstand.
5. Eimer hochwinden, Kurbel lösen und zum Bergeplatz gehen.
6. Den Originalgriff mit kontrollierter Oberkörpervorlage greifen, Eimer mit der zweiten Hand übernehmen.
7. Zweihändig kippen und Wasser in die tatsächliche Krugöffnung gießen.
8. Eimer über dem Rand zurückführen und wieder am Seil übergeben.
9. Zur Winde gehen, Eimer sichern und Kurbel lösen.
10. Zum Krug gehen, den gefüllten Krug greifen und in die vorhandene Tragehaltung übergehen.

Der Spindelwinkel folgt auch während des seitlichen Bergens der tatsächlichen Seillänge. Der Eimer kann dadurch nicht horizontal bewegt werden, während die sichtbare Spindel unverändert bleibt und das Seil länger wird.

Handgewichte werden ein- und ausgeblendet. Die Wasserüberlagerung rotiert ausschließlich den vorhandenen Wirbelsäulenknochen und die vorhandenen Armketten. Sie verändert weder Knochenlängen noch die Beinkette oder den Kollisionskörper. Die stärkste Vorlage beträgt 55 Grad beim kurzen Bergen des Eimers. Das ist eine technisch gemessene Lösung und weiterhin ein Gegenstand der visuellen Abnahme.

## Pause, Laden und bestehende Autoritäten

Ein pausierter GameWorld hält die Objektuhr und die Bewegungsanforderung an. Der geskriptete Familienfilm darf seine eigene vorhandene Gießuhr weiter ausdrücklich abtasten. `GameWorld.setup()` beendet bei einem neuen oder geladenen Zustand die alte Wasserpräsentation und stellt die Originalteile auf ihre kalibrierten Ruhetransformationen zurück.

Der vorhandene Missionsbefehl bleibt autoritativ. Er schreibt den erfolgreichen Wasserzustand weiterhin vor dem visuellen Ablauf; diese Änderung führt keine zweite Quest- oder Inventarautorität ein. Ein währenddessen gespeicherter Zustand wird beim Laden entsprechend der vorhandenen Save-Semantik als getragener Krug dargestellt. Eine streng erst nach der Animation bestätigte Wasseraktion wäre eine separate Änderung am Missionsvertrag.

## Messbare Prüfung

Engine: `Godot 4.7.2.stable.official.ed1daf0bf`.

`prototype/tests/i01_water_interaction_test.gd` verwendet die tatsächliche `GameWorld._move_player()`-Methode, den Originalziviljugendlichen und den importierten Produktionsbrunnen mit Produktionskollision. Der Startpunkt liegt auf der gegenüberliegenden Seite des Brunnens. Der Test durchläuft den vollständigen Ablauf mit einer Pause, prüft alle Stationswechsel, eine Unterbrechung, einen blockierten Anlauf und die Originalrigs in LOD 0–3.

| Messung | Ergebnis |
|---|---:|
| Assertions im Interaktionstest | 36 / 36 bestanden |
| Gesamtablauf einschließlich Weg und Ausrichtung | 28,0833 simulierte Sekunden |
| Größter voller linker Wrist-Kontaktfehler | 0,000291 mm |
| Größter voller rechter Wrist-Kontaktfehler | 2,652 mm |
| Größter Wrist-Schritt an einer Phasengrenze bei 60 Hz | 3,686 mm |
| Größter physischer Root-Schritt bei 60 Hz | 18,367 mm |
| Kleinster horizontaler Abstand zur Brunnenmitte | 850,817 mm |
| Fußverschiebung allein durch die Wasserüberlagerung | 0 mm |
| Größte Änderung einer Knochensegmentlänge durch die Überlagerung | unter 0,00021 mm |
| Originalrig-LOD 0–3: beide Gießkontakte | jeweils innerhalb 12 mm |

Eine nachgeschaltete Prüfung der echten Meshvertices entdeckte außerdem, dass der Produktionsoptimierer die statischen Brunnenknoten in `village_well_00..06` umbenannt hat. Eine ausschließliche Abfrage der ursprünglichen Knotennamen hätte den sichtbaren Steinrand zu hoch belassen, obwohl die Kollision schon angepasst war. Die endgültige Kalibrierung verwendet deshalb die erhaltene Mesh- beziehungsweise Materialidentität. Der native Vertextest misst jetzt tatsächlich 0,620000 m Randhöhe und 0,037367 m Eimerfreigang; wiederholtes Binden verändert diese Maße nicht. Der zunächst fehlgeschlagene Prüflauf ist als `asset-contract-before-static-role-fix.log` erhalten.

Die erste Fassung des Runtime-Gates fand 17,8 mm Kontaktfehler. Der Grenzwert wurde nicht gelockert. Die Folgeanalyse lokalisierte den Fehler an einer zu ungenau erreichten Bergestation. Nach genauerem Anlauf und einer körpernäheren Bergestation sank der Fehler auf den oben dokumentierten Wert; gleichzeitig ließ sich die notwendige Oberkörpervorlage von 70 auf 55 Grad reduzieren.

Weitere vorhandene Gates:

- `i01_well_asset_contract_test.gd`: 54 / 54 bestanden, einschließlich Originalmesh-Bindung, Wiederherstellung und Wechsel des importierten Brunnens.
- `operation_prima_water_test.gd`: 29 / 29 bestanden, einschließlich Wasser-LOD, tatsächlicher Strahlendpunkte, ungültiger Eingaben und Wiederholung/Abbruch.
- `i01_flow_test.gd` und `i01_playthrough_test.gd` wurden auf beobachtete Wasserphasen und ausdrückliche Annäherungserfolge umgestellt. Die alten festen Wartezeiten des 6,6-s-Ablaufs wären für den neuen körperlichen Ablauf fachlich falsch. Ihr vollständiger Weltlauf ist separat zu protokollieren.

Reproduktion:

```sh
godot --headless --path prototype --fixed-fps 60 --script res://tests/i01_water_interaction_test.gd
godot --headless --path prototype --script res://tests/i01_well_asset_contract_test.gd
godot --headless --path prototype --script res://tests/operation_prima_water_test.gd
```

Gesicherte Rohprotokolle: `docs/44_integration/evidence/evolution_water_20261130/interaction.log`, `asset-contract.log`, `water-effects.log`; die Arbeitskopien liegen zusätzlich in `artifacts/evolution/water/`.

## Offene visuelle und Geräteabnahme

Die Zahlen messen echte Skeleton-, Mesh- und Körperpositionen in Godot. Wrist-Zieltreue ersetzt keine Prüfung der sichtbaren Handhaut, Fingerstellung oder des Arm-/Eimerfreigangs. Die Originaljugendlichen besitzen nur die vorhandenen gruppierten Fingerhilfsknochen; eine vollständige neue individuelle Fingergriffanimation wurde hier nicht hergestellt. Auch die sichtbare Belastung beim starken Vorbeugen, Gesicht/Blick während der Interaktion und die Wirkung aus der tatsächlichen Spielkamera bleiben in einer Bewegungsaufnahme zu prüfen.

Der einzelne isolierte Test ist keine vollständige Anfangsmissionsabnahme. Android-Hardware, Touchgefühl, Vulkan-/Treiberwirkung und thermisches Verhalten wurden durch diese Arbeit nicht gemessen. Eine neue APK wird hier weder behauptet noch ausgeliefert; das übernimmt die übergeordnete geprüfte Integrations- und Produktionsrunde.

## Abgleich mit dem neu entdeckten Kamera-Nachfolger

Der spätere Ref `fix/evolution-well-interaction-support-20261130` bei `3a8dabceaf6a14831fb5303f9ffc25237be5e493` wurde nach der ursprünglichen Inventur entdeckt und mit der Wasserarbeit verglichen. Er verändert die Wasser- und Armdateien nicht. Seine vorhandene Brunnenkamera-Korrektur betrifft den Freund Marcus: sichtbare Figurenabfrage, tatsächliche Augenhöhe, Detail-Lock und Kulissen-/Linsenkollision. Diese Integration ist eine eigene, kompatible Ergänzung durch die Integrationsagenten; die entsprechenden Kamera-Gates sind im Gesamtprotokoll nachzuweisen. Die Schulterkamera-Anbindung in `GameWorld._update_camera()` wurde wortgetreu aus diesem Ref übernommen.
