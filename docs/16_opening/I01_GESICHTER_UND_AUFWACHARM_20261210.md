# I-01 Gesichter (Junge, Julia, Silvanus) und Arm beim Aufwachen – 10.12.2026

Begrenzte Ausnahme von Heinz vom 10.12.2026, nur für die Mimik: eigener
Ruheausdruck, natürlich versetztes Blinzeln und zur Stimme passende Mundbewegung
für den Jungen, Julia und Silvanus. Keine neue Körperanimation, kein neues Modell,
keine Meshy-Credits. Die Meshy-Figuren und ihre Identität bleiben unverändert.

## Gesichter

| Datei | Änderung |
|---|---|
| `prototype/scripts/visuals/facial_motion.gd` | `PERSONAS` je Figur (Ruhe-, Sprech- und Zuhörausdruck, Blinzelabstände, Doppelblinzeln, Kieferobergrenze); geschlossene Lider im Schlaf, Öffnen beim Aufwachclip; versetztes, deterministisches Blinzeln auch in Filmposen und im Dialog |
| `prototype/scripts/audio/face_driver.gd` | `jaw_morph_cap`: weiche Obergrenze für `JawOpen`, nur wo die Figur sie verlangt |
| `prototype/scripts/visuals/village_person.gd` | Persona nur für Meshy-Figuren setzen, Lider in Filmposen fortschreiben, Dialogzeile als Blinzelsaat, `face_jaw_cap()` |
| `prototype/scripts/main.gd` | Sprecher-Kieferobergrenze an den FaceDriver übergeben |
| `prototype/tests/facial_persona_test.gd` | 23 Prüfungen (Ruheausdrücke, versetztes Blinzeln, Schlaf/Aufwachen, Kieferobergrenze), registriert als `facial_persona` |

Kieferobergrenze: nur der Junge (0,35), weil sein volles `JawOpen` die Lippen zu
Streifen zieht. Julias und Silvanus' Meshy-`JawOpen` dreht den Kiefer nur etwa 6°;
sie brauchen den vollen Bereich (`tests/live_npc_voice_test.gd`).

Die fünf Gesichtsformen des Jungen (Blink_L, Blink_R, JawOpen, Smile, BrowDown)
liegen als privates Modell außerhalb des Repositorys; ohne sie bleibt sein Gesicht
wie bisher. Sicherung: Google Drive, Ordner `meshy-junge-gesichtsformen-20261210`,
SHA-256 zurückgelesen, Freigabe eingeschränkt.

## Arm beim Aufwachen

Gemessen (headless, Strahlen Arm → Hand → Mittelfinger): Ab 1,1 s des
Aufwachclips lagen die rechten Finger 11,5 cm in der Westwand (`WallWest`) – der
sichtbare Armstumpf. Die Wand liegt 0,445 m westlich der Lagermitte, der Tisch
0,41 m östlich, die Schultern 12 cm innerhalb der Lagerkante.

Korrektur nur in der Platzierung: `I01Wake.ROOM_SHIFT = 0.14` m zur Raumseite.
Danach 0 Wandtreffer über den ganzen Clip, Fingerspitzen 2,5 cm vor der Wand.
Der Aufstehclip wird nicht erzwungen. Neue Prüfungen: `i01_wake_test`
(Verschiebung zur Raumseite, 0,10–0,18 m) und `i01_flow_test` (kein Arm durch die
Hauswand während des Aufwachens).

## Nachtrag: Lider und Aufwach-Kamera

Julias Lider schlossen beim Blinzeln ungleich und wirkten wie ein Zwinkern
(am Lager im selben Bild links 0,60, rechts 0,32). Ursache war ein Versatz von
11 ms zwischen beiden Lidern. Jetzt `FacialMotion.LID_LAG = 0,004 s`; im selben
Bild links 0,60, rechts 0,50. Neue Prüfung in `facial_persona`: Lidunterschied
höchstens 0,12 über 3000 Sprechbilder.

Beim Jungen blieb bei geschlossenen Lidern ein heller Spalt am Unterrand.
`tools/characters/add_face_shapes.py` hat dafür die Optionen `--lid-closes` und
`--lower-rim-mm`; mit den Vorgaben entsteht das bisherige Modell bytegleich.
Das lokale Modell ist mit `--lid-closes 1.0 --lower-rim-mm 0.8` gebaut und im
selben Drive-Ordner gesichert (Dateien `*.lid10.*`, SHA-256 zurückgelesen,
Freigabe eingeschränkt). Grenze: Die bräunliche Lidtextur bleibt sichtbar; das
liegt an der Textur, nicht an der Form.

Nach der Verschiebung um 0,14 m zeigte die Aufwach-Einstellung (`i01_bed`) nur
noch die Tischplatte. Die Tischkante steht jetzt 0,24 m neben den Augen. Die
Regie kürzt eine verdeckte Kamera nur, wenn danach mehr als 0,26 m Abstand
bleiben, und ließ sie deshalb hinter dem Tisch stehen (Treffer 0,35 m vor den
Augen). Vor der Verschiebung lag der Treffer bei 0,56 m, und die Kamera rückte
auf 0,40 m heran.

Neue Lage relativ zum Gesicht: 0,22 m zur Raumseite, 0,40 m zu den Füßen,
0,40 m hoch (leichte Fahrt auf 0,21/0,38/0,38), also innerhalb der Tischkante.
Sie wurde aus sechs gerenderten Kandidaten nach dem Bild gewählt; das Gesicht
ist bei 0 s, 1,4 s und 2,6 s frei. Neue Prüfung in `i01_flow_test`: Beim
Aufwachen steht zwischen Objektiv und Augen kein Kollisionskörper. Vorher war
sie in 30 von 30 Proben rot (`TableCollision`), nachher ist sie grün.

## Nachtrag: Marktwache, Bewohnertest, Krug und CI (Stand `7b0394c98`)

Marktwache (`f498e90db`), gerendert mit 1280×720 in `city_watch_test`
(Aufnahmen `marktwache-marsch`, `-streit` und `-handgemenge`):
- Ergebnis: 62 Prüfungen, 0 Fehler.
- Sechs Kampffiguren marschieren im Verband. Ein Marschstück misst 1,69 m in
  75 Physikbildern, der größte Einzelschritt 0,031 m.
- Die Wache stellt den Jungen und weicht beim Streit zurück.
- Das Datum „5. März 106 n. Chr.“ im Handgemenge-Bild stammt aus der
  Erwachsenen-Altvorlage des Tests (Kalenderstart 100 n. Chr.). Mit dem
  Spielstand von 58 v. Chr. hat es nichts zu tun.

Bewohner-Katalogtest (`7b0394c98`):
- Lokal mit vorhandenen Figuren: 31 Prüfungen, 0 Fehler.
- In der CI: 8 von 27 rot, am Vorgänger `ddba782a0` noch 11 von 27.
- Rot bleiben „both actors retain actual LOD 0–3“ und „each named resident
  wears their own figure's distinct clothing at LOD 0–3“. Livia und Cassia
  tragen eigene Meshy-Figuren, und die stellt die CI nicht bereit. Ob sie das
  aus dem Archiv darf, entscheidet Heinz.

Krug (Arbeitsstand auf `claude/wip-krug-kamera-20261210`, PR #265, nicht
freigegeben), Nahaufnahmen gerendert mit 1280×720:
- Beim Tragen sitzt der Henkel in der Fingerbeuge.
- Beim Greifen und Aufrichten liegt die Hand nur oben auf dem Henkelansatz.
- In der Spielkamera verdeckt der Rücken des Jungen den Griff.
- Ursache: Im gekauften Clip `collect_object` liegt die Fingerbeuge im
  Zugriffsmoment 0,34 m über dem Boden. Das ist die Henkeloberkante
  (`TAKE_GRIP`). Die Tragestelle im Henkel (`JUG_GRIP`) liegt 6 cm tiefer.
- Vorschlag, nicht umgesetzt: Der Krug steht auf einem flachen Brett oder
  Stein von etwa 6 cm. Dann greift die Hand mit dem unveränderten Clip in den
  Henkel.

CI an `7b0394c98`:
- Fünf Jobs brachen beim Herunterladen ab, mit HTTP 503/504 bei der
  Godot-Release-Quelle bzw. bei der Bereitstellung der Originale.
- Ein Neustart über die Schnittstelle ist der Claude-App nicht erlaubt
  (HTTP 403). Gegen 17:30 Uhr antwortete die Godot-Quelle wieder mit HTTP 200.
- Die übrigen roten Jobs sind dieselben wie an `ddba782a0`, mit den Ursachen
  aus dem PR-Befund zu `c3a7b82ce`.

## Nicht nachgewiesen

- keine Geräteprüfung auf Android
- kein APK (ausdrücklich nicht beauftragt)
