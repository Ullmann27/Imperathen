# IMPERATHEN · Figurenlabor vom 02.12.2026

Ausgangspunkt ist der geprüfte PR #253 auf
`24cfc87692d5a8a657a8ac0d8fb824b646a3d780`. Arbeit auf
`feature/imperathen-character-reference-20261202`. Die Vorgabe von Heinz zur
Werkzeugnutzung steht für Folgeaufträge in [AGENTS.md](../../AGENTS.md).

## Was aus den Werkzeugen vorliegt

- **Meshy-Original Caesar** `daf2d776-1be5-4960-bdec-bbab84523699`. Die echten
  GLB-Bytes stimmen mit dem früheren Originalarchiv überein
  (`97248940` Bytes, SHA-256 `9b0889c2397296aa4ffc4ca83182a7ad64e5c0703b9a59de20e453be0ca0d051`).
  In Godot geladen und im Figurenlabor gerendert. 2.245.620 Dreiecke, drei
  Bildtexturen, keine Hautbindung, keine Animationsspur. Geeignet als Quelle für
  Gesicht und Material, nicht als direkt installierbares Modell. Die Kranz- und
  Prunkausstattung ist nicht das Design für den Feldauftakt 58 v. Chr.
  Zwei lokale Blender-Arbeitsfassungen mit 30.000 bzw. 120.000 Dreiecken
  wurden in Godot gerendert. Beide zeigen noch sichtbare Material- bzw.
  Geometrienähte im Nahbild. Kein automatischer Ersatz für das Original.
- **Meshy-Alternative Caesar** `01a20926-85e5-70be-a646-d57d40c474d0`: echte
  separate Geometrie, 31.457 Dreiecke, ohne Texturen und ohne Skelett. Nicht
  eingewechselt. Der Preis für die Texturverfeinerung überschritt das Guthaben.
- **Sextus, Vibius**: dieselben rollenfesten Meshy-Modelle wie im Eigentümer-Manifest.
  Kein Retexturing, keine Rollenänderung. Der junge Held stammt aus dem
  gerüsteten Originalarchiv. Das ist der Formvergleich, keine Freigabe der
  Rüstung für den unbewaffneten Dorfbeginn. Die zivile Produktionsfassung und ihr
  Bewegungsdatensatz werden dadurch nicht ersetzt.
- **Runway** `7ff88909-4644-4995-a16c-94dfe68e05e5`: echter 1280 × 720
  Marschfilm, 5,041667 s, ohne Ton, SHA-256
  `67d6a3897c37d135417aca238a9333cf54d0e086033600f9d673cac03872facd`.
  Sichtreferenz für Variation, Gewicht und Licht, kein Rig, kein FBX und keine
  bestätigte Einstellung mit 3.000 sichtbaren Soldaten. Keine kostenpflichtige
  Neugenerierung. Im verbundenen Konto blieb jeweils ein Credit bei Runway und Meshy.
- **Caesar-Audio**: der vorhandene Dialog `I-00.i00_caesar` aus dem
  Voice-Manifest, Original-Ogg SHA-256
  `cb68d6066a01c203ba030ce3743b4b7dc4aa17295f62ac7d48f49c8eb1795749`.
  Eine Hörprobe ist getrennt vom bisher ungeriggten besseren Modell. Keine
  Ersatzstimme für Vibius oder Sextus.

## Lokaler Nachweis und Grenze

`prototype/tests/character_cast_motion_review.gd` verwendet dieselben drei
gehashten Modellquellen, ihren echten Skelettimport und den vorhandenen
CharacterCore. Separater Boden und Aufnahme, keine Änderung an Kampagnenszenen,
Missions-IDs, Rollen oder Speicherständen. Die Bedingungen des Tests verpflichten
zu getrenntem Gehen und Laufen, gemessener Bremsphase mit Resttempo unter
0,05 m/s, Drehphase und erfassten Standfußzuständen. Die Höhenmessung ist ein
Knöchel-Proxy. Zusätzlich werden 32 native Hautstichproben je Figur beim
Gehen mit dem bestehenden Messwerkzeug abgenommen. Die Messprobe ist keine
visuelle oder formale Abnahme des Fußkontakts. Gemeinsame Bewegungsquellen
sind noch kein individuelles Motion-Capture für die drei Rollen.

Der grafische Lauf mit Godot 4.7.2 erzielte auf dem flachen Laborboden bei
allen drei Figuren 1,45 m/s beim Gehen und 3,799 m/s beim Laufen. Das Resttempo
nach der Bremsphase lag zwischen 0,014 und 0,017 m/s. Die Ergebnisse enthalten
auch dokumentierte Drehphasen und Standfußzustände. Als weitere Rig-Proben
spielten der Held seinen Kampfclip ohne Gegner, Sextus die Arbeitsgeste und
Vibius die Sprechgeste ohne Stimme. Kein Kampfschaden, Missionsfortschritt oder
angesteuertes Lippenmodell wird aus diesen Proben abgeleitet.

Der separate Headless-Lauf nach der grafischen Aufnahme hat auch die
deformierten Sohlen ausgewertet. Die größte lokale Durchdringung des Bodens
betrug etwa 18,5 mm beim Helden, 12,2 mm bei Sextus und 15,1 mm bei Vibius.
Gesperrte Kontaktabschnitte zeigten weiter Sohlenverschiebung. Der
Versuch benutzt einen kurzen 24-FPS-Ablauf inklusive Anlaufen und kein
freigegebenes Rokoko-Material. Sauberer Spiel-Fußkontakt bleibt offen.

Reproduzierbar mit einem Material-Checkout und dem verifizierten Archiv-GLB:

```bash
IMPERATHEN_ISOLATED_TEST=1 godot --path prototype --headless --fixed-fps 24 \
  --script res://tests/character_cast_motion_review.gd -- \
  /absolut/hero_meshy_italia_0.glb /absolut/figuren-bewegung.json
```

Der frühere generische Frontier-Caesar und die Frontier-Legionärprobe sind
visuell verworfen. Der Meshy-Signifer ist eine Stilreferenz aus einer späteren
Epoche, kein Ersatzmodell für die Republik von 58 v. Chr.

## Reihenfolge für die echte Produktion

1. Caesars individuelles Gesicht aus dem Original erhalten, 58-v.-Chr.-Kleidung
   separat bauen, Gesicht und Körper auf ein echtes Rig übertragen und seine
   vorhandene Stimme mit Lippenbewegung verbinden. Brutus erhält ein eigenes
   Gesicht und Rollenprofil. Keiner benutzt einen umgefärbten Frontier-Körper.
2. Ersten republikanischen Legionär mit korrekter Ausrüstung, glaubwürdigem
   Material, Hand-Requisit-Kontakt und belastetem Standfuß in Godot prüfen.
   Dann weitere Gesichter, Körperbauten, alters- und rollenabhängige Bewegungen.
3. Pro benannter Dorffigur Identität, Familie, bestehende Missionen, eigene
   Stimme und Bewegungsprofil verbinden. Mehrere Animationen abnehmen, darunter
   Start, Gehen, Laufen, Abbremsen, Drehen, Greifen und passender Spielkampf.
4. Überprüfte Römer in Nah- und Fernstufen in den separaten Filmaufbau
   übernehmen. Die verlangte sichtbare Personenzahl im tatsächlichen Film
   nachweisen. Filmabnahme und mobile Godot-Performance getrennt prüfen.

Der Original-Rokoko-Clip, der echte FBX-Export und der articy-Projektexport
wurden durch diesen Figuren-Nachweis nicht ersetzt oder bestätigt.
