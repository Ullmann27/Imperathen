# Marcus: Dialogkamera, tatsächliche Dialogfläche und Kamerarückgabe

## Abschließendes Ergebnis auf frisch importierten Ressourcen

Maßgeblich sind ausschließlich die vier `fresh-*`-Läufe in
`fresh-native-runs.json` und die finalen Eingänge in `final-inputs.json`.
Engine: **Godot 4.7.2.stable.official.ed1daf0bf**, native Headless-Ausführung
mit `--fixed-fps 60`.

| Originalbeleg | Prüfungen | Fehler | Exit |
|---|---:|---:|---:|
| `fresh-baseline.log` | 140 | 37 erwartete Assertions | 1 |
| `fresh-fix.log` | 140 | 0 | 0 |
| `fresh-camera-collision.log` | 57 | 0 | 0 |
| `fresh-camera-shoulder.log` | 52 | 0 | 0 |

Die **249 positiven nativen Kontrollen** liefen auf derselben endgültigen
GameWorld-Datei und demselben eingefrorenen Rohressourcensatz. Die positiven Logs
enthalten keine `ERROR`, `SCRIPT ERROR`, Warnung oder gemeldeten Objektlecks.
Die 37 Fehlerzeilen der Baseline sind tatsächliche fehlgeschlagene Assertions;
auch dort gibt es keine Script-Ausnahme, Warnung oder Leckmeldung.
Befehle, Zeitpunkte, Laufzeiten, Exitcodes sowie Test-/Quell-/Loghashes stehen im
Laufbeleg. Baseline und Fix verwenden exakt dieselben endgültigen Testbytes.

| Eingang | SHA-256 |
|---|---|
| Basis-GameWorld aus `3a8dabceaf6a14831fb5303f9ffc25237be5e493` | `48d4070f351f1b0277fd1b7dccb6c471968e409ffd6a25afb98a850ff57fd77f` |
| Endgültiger GameWorld-Fix | `6248a93e33b989eabaa62a9d36a3d57ca301ef2bf313e15e2d085fcca4e4ae6a` |
| Endgültiger `companion_dialog_camera_test.gd` | `e49cfa88a2368bb4fa72c9597fe82dba39b75efa05343fc8b2ae9e3bccc1ea60` |
| Gemeinsamer Rohressourcensatz | `d4bfbaee901b398cf6af0bd48ef73310ed66de96aaa3124cd95ce6f5f9a8a0a8` |

## Reproduzierte Fehler und enger Eingriff

Der gewöhnliche I-01-Dialog lief bereits über
`GameWorld.perform_interaction()` → `Main._on_world_action()` →
`Main._show_companion()` → `GameWorld.focus_companion_gaze()`.
Der letzte Helper setzte nur Blickkontakt. Die Kamera blieb in der normalen
Schulteransicht, auch wenn sie vom Sprecher wegzeigte. Der Dialog und die
Kontaktoption konnten geöffnet sein, während der tatsächliche Augenanker und
der Torso außerhalb des Kamerabildes lagen.

Ein erster Fokus auf die Bildmitte beseitigte den Frustumfehler, reichte aber
nicht aus: Die echte Dialogfläche verdeckte den Sprecher in mehreren bereits
vorhandenen Fold-Dichtefällen. `fresh-ui-density-probe.log` dokumentiert diese
zehn tatsächlichen Überdeckungen mit `Control.get_global_rect()`. Bei 125 Prozent
Oberfläche beginnt beispielsweise das Cover-Landscape-Panel bei y = 262,8 von
720, während die Augenlinie der ersten Korrektur bei y = 360 lag. Dies ist ein
zusätzlicher Fehler im wirklichen Dialoglayout, keine angenommene Deckfläche.

Der endgültige Fix verändert nur die vorhandene GameWorld-Fokus-/Kameraführung:

- `focus_companion_gaze()` aktiviert den bestehenden
  `VillagePerson.set_conversation_focus(true)` und den bestehenden Gaze-Fokus.
  Die Kamerarichtung liegt 45 Grad seitlich zur Verbindung zwischen den Figuren,
  damit der tatsächliche Spieler-Collider die Sprecherblicklinie bei geringem
  Abstand nicht verdeckt.
- `_update_camera()` nutzt diesen sichtbaren Gaze-Aktor während des pausierten
  Personendialogs. Kollisionsanker ist sein wirklicher `gaze_anchor()`; dieselbe
  `CameraObstruction`-Instanz prüft und platziert dieselbe vorhandene Kamera.
- Erst nach der überprüften Platzierung wird die Augenlinie auf 16 Prozent der
  Bildhöhe komponiert. Der vertikale Faktor stammt aus
  `Camera3D.get_camera_projection().y.y` und berücksichtigt damit die tatsächliche
  Projektion, `keep_aspect` und den Viewport. Es wird kein pauschaler Welt-Y-
  Versatz verwendet. Auch eine verkürzte Kamerastrecke erhält diese Bildlage.

20 Prozent genügten im gezielten Wandfall bei Cover-Portrait und 125 Prozent noch
nicht: Der Torso lag bei y = 1309,3 hinter dem bei y = 1250,4 beginnenden Panel
(`fresh-ui-wall-probe.log`). Mit 16 Prozent liegt der Torso in diesem Fall bei
ungefähr y = 1200,6, die Augenlinie bei y = 477,8; beide sind im Bild und vor der
Paneloberkante. Diese konkrete Restlücke begründet den endgültigen Wert.

Es gibt keinen neuen NPC, keine neue Kamera, keinen zusätzlichen Save-Zustand
und keinen zusätzlichen Dialogregisseur. `main.gd`, Dialogtexte, Schriftgrößen
und UI-Inhalte bleiben unverändert. Blickkontakt und Talk-Modus werden weiterhin
über den vorhandenen `clear_frontier_focus()` freigegeben. Der vorhandene
Sprachmechanismus und die Entfernungs-LOD behalten ihre Detailhoheit; der Fix
führt keinen weiteren LOD-Pin ein.

## Was der endgültige Test tatsächlich prüft

Die Fixture führt vollständige Produktionsklassen aus: Main, GameWorld,
WorldModel, GameUI, VillagePerson und CameraObstruction werden von Godot regulär
geladen. **Keine Produktionsmethode wird extrahiert oder als Formel nachgebaut.**
Die zwei Fixture-Unterklassen ersetzen nur den umfassenden Weltaufbau und den
anfänglichen Menüaufbau. Spieler und Marcus entstehen über die echten
GameWorld-Builder. Das echte WorldModel setzt die I-01-Hofentscheidung um; der
echte Interaktionsweg öffnet den tatsächlichen Brunnendialog samt Kontaktoption.
Hintergrunddorf, übrige Bewohner und die vollständige Missionsroute gehören
nicht zu dieser isolierten Prüfung.

Geprüft sind:

- Native Kameraprojektion bei 1280 × 720, 2184 × 1968 und 1080 × 2520, jeweils
  bei 2,8 m und 0,8 m Interaktionsabstand. Die ursprüngliche abgewandte Kamera
  dient als negative Kontrolle.
- Die tatsächlich berechneten Dialogrechtecke nach Frame-/Layoutverarbeitung
  und dem vorhandenen `LowerThird.refit()`, mit der realen I-01-Zeile bei
  UI-Skalierung 1,0 und 1,25. Zusätzlich zu den drei Auflösungen kommen die
  bereits in `roman_hud_test.gd` vorhandenen Dichte-Fixtures zum Einsatz:
  1680 × 720 / 1,76; 1280 × 1153 / 1,35; 1280 × 2986 / 3,14.
  Diese Werte sind vorhandene Testfälle, keine hier gemessenen Gerätedaten.
- In **jedem** Layoutfall müssen dieselben Augen-/Torsopunkte zugleich im echten
  Camera3D-Frustum, innerhalb eines vierprozentigen Bildinsets und außerhalb
  des tatsächlichen Panelrechtecks liegen. Außerhalb des gesamten Bildes liegende
  Punkte können daher keinen falschen Layout-Erfolg erzeugen.
- Eine reale Wand blockiert die ursprüngliche Dialogposition. Der bestehende
  Kollisionssolver zieht die Kamera zurück. Auch die Kombination mit dem
  vorhandenen Cover-Portrait-Dichtefall und 125 Prozent Oberfläche wird geprüft.
- Native Sichtstrahlen und Kameravolumen gegen echte Boden-/Wand-Geometrie und
  die beiden tatsächlichen Actor-Collider. Beide Actor-Positionen sowie
  Benutzer-Yaw, Pitch und Zoom bleiben durch den Kamerafokus unverändert.
- Der tatsächliche „Weitergehen“-Knopf gibt die vorherige freie
  Kameratransformation zurück und erzeugt keinen erfundenen Begegnungseintrag.
  Danach reagieren vorhandene Kameraeingaben und `move_and_slide()` wieder.
  `Main._show_menu()` und `Main._resume()` lassen keinen alten Dialogfokus stehen.
  Ein versteckter Marcus erhält keinen neuen Dialogfokus.

Die bestehende Android-Zurück-Regel bleibt erhalten:
`GameUI.handle_back()` verlangt im gewöhnlichen Dialog eine Antwort und lässt
die Auswahl offen. Der Test behauptet keinen Abbruch durch Zurück; das Beenden
erfolgt über die vorhandene „Weitergehen“-Auswahl.

## Frischer Import und stabile Herkunft

Der private Prüfstand `/tmp/imperathen-dialog-import-qa` wurde ohne übernommene
`.godot`-Dateien neu angelegt. Tatsächlich erforderliche ursprüngliche GLBs,
externe Texturen, Daten, UI-Ressourcen und ursprüngliche Importvorgaben wurden
kopiert. Quellhashes wurden vor/nach der jeweiligen Kopie und vor Abschluss des
Snapshots verglichen. Dynamische Nebenressourcen der echten Builder/UI wurden
nach dem ersten Fixturelauf ergänzt; sie stehen in
`fresh-additional-snapshot.json`.

Die endgültigen vier Läufe verwenden **206 rohe Dateien mit 113.878.508 Bytes**.
Vorher-/Nachher-Abweichungen dieses privaten Rohsatzes sind leer. Der Satz ist
in `fresh-native-runs.json` vollständig einzeln gehasht; die ursprünglichen
Kopierbelege sind `fresh-raw-snapshot.json` und
`fresh-additional-snapshot.json`.

Godot hat die Ressourcen selbst regulär importiert. Ein erster Importprozess
endete mit Exit 137; dessen Ursache wurde nicht verifiziert
(`fresh-import-attempt1.log`). Danach wurden ausschließlich im privaten
Testprojekt `editor/import/use_multiple_threads=false` und
`threading/worker_pool/max_threads=1` verwendet. Die normalen Importläufe in
`fresh-import.log` und `fresh-import-additional.log` endeten mit Exit 0.
Es wurden keine Produktsettings, Qualitätsgrenzen oder importierten Cachedateien
manuell verändert. Importsteuerung und Projektbytes sind dokumentiert.

`final-inputs.json` bindet 543 kopierte Produktions-/Testeingänge ohne
Quellabweichung sowie die tatsächlichen frisch erzeugten Rig-PackedScenes.
Für alle acht betrachteten Marcus-/Spieler-GLBs stimmen die von Godot erzeugten
Quell-MD5 mit den privaten Rohdateien und die Ziel-MD5 mit den jeweiligen
importierten Ressourcen überein. Die Cachedateien wurden hierfür nur gelesen.

Marcus verwendet sein tatsächliches separates Nahmodell mit 13 sichtbaren
Mesh-Knoten; der Spieler die tatsächliche zivile Meshy-Jugendfamilie. Die vier
Marcus-GLBs und die Augen-Kalibrierung sind **abgeleitete materialisierte
Ressourcen**, keine direkt versionierten Baseline-Blobs. Ihre Größe und SHA-256
wurden einzeln gegen den bestehenden
`marcus_host_reuse_20261130/receipt.json` geprüft: alle fünf stimmen exakt.
Ein fremder Recovery-Erfolg wird ausschließlich auf diese bytegleichen Dateien
bezogen. Der Dialogtest ist kein zusätzlicher vollständiger Vier-LOD-
Bewegungsnachweis.

Das aktive Hauptcheckout wurde nur gelesen, nicht verändert oder als Testprojekt
gestartet. Die Ergebnisse gelten für den konkret kopierten Rohsatz und die oben
gebundenen Support-Quellen. Der inzwischen weiterentwickelte Hauptchat-Stand,
insbesondere dessen Vor-Bekanntschafts-Gravitation/Bewegung in
`companion_world.gd`, ist damit nicht automatisch abgenommen. Die gemeinsame
Revision muss den zusammengeführten Pfad erneut prüfen.

## Historische Belege und offene Grenzen

Die älteren `baseline.log`, `fix.log`, `camera-*.log`, `native-runs.json` und
`inputs.json` gehören zum früheren Prüfstand mit vorhandenen Hostimporten.
Während dieser Phase änderten sich die vier rohen zivilen Spieler-GLBs parallel
im Hauptcheckout. Die damaligen importierten Rig-PackedScenes blieben zwar
bytegleich, dieser alte Nachweis wird aber **nicht** als aktuelle Import- oder
Produktabnahme verwendet. Die neue frische Kohorte schließt diese Snapshotlücke.

Die `fresh-ui-*probe.log`-Dateien bewahren die tatsächlichen Zwischenbefunde:
fehlende dynamische Fixture-Ressourcen, anschließend die reale UI-Überdeckung
und zuletzt den einzelnen zu tief liegenden Torso im Wandfall. Sie sind keine
Abschluss-PASS-Belege. `pre-inset-review/` bewahrt den 114-Prüfungen-Durchlauf vor
der zusätzlichen Absicherung gegen außerhalb des Bildes liegende Layoutpunkte.
Keiner dieser Zwischenstände ersetzt die abschließenden 140/0-Prüfungen.

Der optionale Capturepfad `IMPERATHEN_COMPANION_CAMERA_CAPTURE=<Ausgabeordner>`
ist vorbereitet: echte Viewport-Bilder, `UPDATE_ALWAYS`,
`RenderingServer.frame_post_draw`, tatsächliche Modelle, neutrale weiße
Fixturebeleuchtung und sichtbare Geometrie des tatsächlichen Testbodens.
Er ist noch nicht erfolgreich grafisch ausgeführt oder visuell abgenommen.
Der einmalige lokale Xvfb-Fähigkeitstest des Bau-Agenten scheiterte bereits an
lokalen Unix-Sockets, bevor Godot startete. Seine unveränderten Belege sind
`framebuffer-capability.json` und `framebuffer-xvfb.log`.

Es gibt deshalb **keine neuen Vorher-/Nachher-Framebufferbilder**, keinen
bestätigten Grafiktreiber und keine visuelle oder Android-Abnahme. Native
Projektion, Physik und wirkliche Control-Rechtecke werden davon getrennt
berichtet. Dieser enge Test belegt weder eine vollständige Dorf-/Missionsroute
noch eine APK- oder Gerätefreigabe. Vollständige Füße oder jede geometrisch
unmögliche Enge werden nicht zugesichert. Für diesen Eingriff wurden keine
Commits oder Remote-Aktionen durchgeführt.
