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

## Nicht nachgewiesen

- keine Geräteprüfung auf Android
- kein APK (ausdrücklich nicht beauftragt)
