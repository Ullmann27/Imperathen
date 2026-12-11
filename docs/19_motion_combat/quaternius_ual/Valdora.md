# Gehen und Joggen in Valdora vergleichen

Der Spieler steuert den zivilen Dorfjungen mit 35 Knochen. Marcus läuft als Begleiter auf seinem eigenen Skelett mit 17 Knochen. Die Szene beginnt bei I-01 und erreicht den späteren Begleitabschnitt über die vorhandenen Missionsbefehle. Für die einzelnen Messstrecken stellt sie nur die Anfangspositionen der beiden Körper wieder her. Anschließend gelten die gewöhnliche Touch-Eingabe, Kollision, Begleitnavigation, Blicksteuerung und Animation des Spiels.

Variante A verwendet beim Jungen seine importierten ACCAD-Bewegungen. Bei Marcus stammen Schrittmaß und Oberkörperbewegung aus dem gemeinsamen ACCAD-Profil. Der vorhandene Beinsolver bestimmt die Fußziele. Variante B überträgt die zwei Quaternius-Clips auf dieselben zwei Körper. Der Vergleich benutzt die separate Datei mit Root Motion für eine unabhängige Messung der Zykluslänge. Die horizontale Bewegung der Spielfiguren kommt immer aus der Spielphysik.

## Eingänge und Lizenz

Die beiden benötigten Originaldateien stehen im Ordner `Unreal-Godot` des kostenlosen Quaternius-Standardarchivs. Die geprüften Dateigrößen, Hashes und das Ergebnis des Godot-Imports stehen in [source.json](source.json). Die mitgelieferte [CC0-Lizenz](License.txt) gilt für die Bewegungsquelle. Die beiden Figuren stammen aus dem Projekt. Den Original-Marcus erzeugt `tools/characters/build_marcus.py`. Der zivile Junge kommt aus der bestehenden Pipeline für den privaten Meshy-Originalbestand.

## Profile erzeugen

Die folgenden Beispiele laufen im Stammverzeichnis des Projekts. `UAL_INPUT` bezeichnet den entpackten Ordner mit den zwei Original-GLBs. `GAIT_QA` ist ein neues Ausgabeverzeichnis außerhalb von `prototype`. Python benötigt NumPy und SciPy. Godot 4.7.2 muss die bereitgestellten Figuren und die gebackenen Valdora-Arbeitsplätze einmal importiert haben.

```sh
mkdir -p "$GAIT_QA"
python3 tools/characters/fit_quaternius_gaits.py \
  --source "$UAL_INPUT/UAL1_Standard.glb" \
  --target prototype/assets/characters/marcus_quality_0.glb \
  --output "$GAIT_QA/marcus.json"
python3 tools/characters/fit_quaternius_gaits.py \
  --source "$UAL_INPUT/UAL1_Standard.glb" \
  --target prototype/assets/characters/hero_meshy_italia_civil_0.glb \
  --output "$GAIT_QA/junge.json"
```

Jedes Profil ist an die Prüfsumme seines Zielmodells gebunden. Die externen Profile werden ausschließlich im ausdrücklich aktivierten Vergleich geladen. Der normale Spielstart verwendet die vorhandenen Figuren und Animationsbibliotheken.

## Mit Figuren und Kollision messen

```sh
export IMPERATHEN_ISOLATED_TEST=1
godot --headless --path prototype --fixed-fps 60 \
  --script res://tests/valdora_gait_comparison.gd -- \
  --variant=A --output="$GAIT_QA/A.json"
godot --headless --path prototype --fixed-fps 60 \
  --script res://tests/valdora_gait_comparison.gd -- \
  --variant=B --baseline="$GAIT_QA/A.json" --output="$GAIT_QA/B.json" \
  --marcus-profile="$GAIT_QA/marcus.json" --boy-profile="$GAIT_QA/junge.json"
```

Jeder Beleg enthält Körperpositionen, Blickrichtung des Körpers, Gangphase und Messpunkte der verformten Sohle. Für die Drift verfolgt der Test denselben, während des Bodenkontakts belasteten Hautpunkt. Anzahl der gültigen Kontaktproben, Einsinken und Abstand zum Boden sind separat aufgeführt. Eine Körperbahn kann exakt übereinstimmen und zugleich sichtbare Fußfehler aufweisen. Deshalb zählen beide Bewegungsberichte sowie die gerenderten Ansichten zur Entscheidung.

## Aufnehmen

```sh
python3 tools/characters/capture_valdora_gait.py capture \
  --plan review --variant A --output "$GAIT_QA/bild-a"
python3 tools/characters/capture_valdora_gait.py capture \
  --plan review --variant B --output "$GAIT_QA/bild-b" \
  --marcus-profile "$GAIT_QA/marcus.json" --boy-profile "$GAIT_QA/junge.json"
python3 tools/characters/capture_valdora_gait.py assemble \
  --a "$GAIT_QA/bild-a" --b "$GAIT_QA/bild-b" --output "$GAIT_QA/vergleich.mp4"
```

Für den Versionsvergleich dieselben Aufnahmeskripte im Basisstand von PR #254 und im neuen Stand verwenden. `--plan brake` zeigt Marcus beim Abbremsen. `--plan turn` zeigt die Kehrtwende des Jungen. Beim Zusammenstellen der beiden Versionsaufnahmen `--versions` angeben. Kamera, Tageszeit und die ausgewählten Physikticks sind in den Berichten aufgeführt. Das Produktionsprofil Leicht hält die Schuhe in der 480 × 270 Pixel großen Ansicht sichtbar. Die Quelldateien und Belege des Vergleichs gehören außerhalb des APK-Ressourcenverzeichnisses abgelegt.

## Bewohner in der laufenden Kampagne prüfen

Der Nachfolgetest startet die italienische Kampagne und erfasst die Dorfbevölkerung und die Geschichtenfiguren an ihren eigenen Arbeitsplätzen. Flavia, Marcellus, Nerva und Lucius erhalten über ihren vorhandenen Verhaltenscontroller die Tagesaktivitäten Erkunden und Ruhen. Die übrigen beobachteten Personen gehen ihrer bisherigen Tätigkeit nach. Der Test zeichnet auf, wie weit der Kollisionskörper tatsächlich läuft und wie sich die gewichteten Punkte der beiden Sohlen zum Boden bewegen. Das Vorzeichen des Bodenabstands gibt an, ob ein Punkt über oder unter dem Boden liegt.

```sh
export IMPERATHEN_ISOLATED_TEST=1
godot --headless --path prototype --fixed-fps 60 \
  --script res://tests/valdora_npc_gait_test.gd -- --output="$GAIT_QA/bewohner.json"
godot --headless --path prototype --fixed-fps 60 \
  --script res://tests/valdora_civilian_slope_test.gd -- --report="$GAIT_QA/bewohner-hang.json"
```

Der zweite Lauf bewegt Julia, Flavia und Marius im vorhandenen Gelände. Er prüft ihre sichtbaren Sohlen in den beiden nahen Detailstufen beim Gehen, beim Joggen bis zum Stillstand und auf einem seitlich geneigten Weg. Für die Zivilmodelle berechnet das Spiel die Sohlenform aus den tatsächlich an den Fuß gewichteten Sandalenpunkten. Bei Darstellern mit eigener Ausrüstung und bei Fernformationen gelten die Bewegungen und Prüfungen ihres jeweiligen Modells.

Die Bewohner halten ihre Schrittlänge über Detailstufen und erneutes Laden hinweg. Der Prüfbericht enthält für die zivilen Figuren zusätzlich die Schrittlänge bei derselben Geschwindigkeit von 1 m/s, geteilt durch ihre jeweilige Beinlänge. Damit lässt sich die persönliche Gangart unabhängig von Körpergröße und Weg vergleichen.
