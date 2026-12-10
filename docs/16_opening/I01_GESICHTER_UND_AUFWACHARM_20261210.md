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

## Nicht nachgewiesen

- keine Geräteprüfung auf Android
- kein APK (ausdrücklich nicht beauftragt)
