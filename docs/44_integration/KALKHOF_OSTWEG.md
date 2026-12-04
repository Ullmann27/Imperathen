# Kalkhof an der Steinbruchstraße

**Spielbarer Vorschauabschnitt, kein neuer Kampagnenstart.** Hinter dem Weidenhof knickt die bestehende Steinbruchstraße bei `(430, −149)` nach Nordosten ab. Auf der ansteigenden Innenseite liegen ein Straßenmarkt, ein Speicher und eine kleine Herberge. „Kalkhof“ ist ein erfundener Umschlagplatz im Umland von Aquileia, kein belegter antiker Fundort. Der Einstieg liegt 54 m vor der Kehre auf dem originalen Weg, nicht im Dorf oder am Osttor.

```sh
godot --headless --path prototype --import
godot --path prototype res://scenes/east_road/kalkhof.tscn
```

WASD/Pfeile zum Gehen, Umschalt zum Laufen, rechte Maustaste ziehen zum Schauen. Auf Touchgeräten: bestehendes Bewegungspad und Blickfläche. Vom Wegweiser über den Hof durch die offene Tür zur Rastbank gehen. Dort bucht **E** oder die Rastschaltfläche die Wartezeit im bestehenden `WorldModel` dieser flüchtigen Vorschau. Um 09:00 liegt die Sackware neben dem Marktstand, um 18:00 im begehbaren Speicher; Licht und Waldrandklang wechseln mit der Tagesphase. Die nächste Rast führt zum folgenden Morgen. Kein Laden oder Schreiben eines Kampagnenspielstands, keine Handelsbuchung und keine zweite Uhr.

## Ressourcen und Grenzen

| Verwendung | Geprüfte Projektquelle |
|---|---|
| Standort, Weg, Höhe und tragender Boden | `regional_footpath.gd`, `regional_terrain.gd`; keine eigene Geländephysik. Beide Schwellen schließen an das Gefälle an; die Wände kollidieren über die importierten Originalmeshes. |
| Gebäude und Hofausstattung | Sechs vorhandene Original-GLBs unter `prototype/assets/world/waystation/`, modelliert in `tools/world/build_willow_waystation.py`. Der Speicher ist für Kopffreiheit gleichmäßig auf 122 % instanziert. Die Quellen bleiben unverändert. |
| Gehölze | Stieleiche, Hasel und Weißdorn aus `assets/vegetation/manifest.json`, generiert mit `art/vegetation/build.py`. Drei Instanzgruppen mit gemeinsam genutzten LOD1-Meshes; projektübliche Stammkollision nur für Bäume. |
| Audio | Originale Wind-/Vogelsynthese aus `assets/asset_manifest.json`; Erd- und Steinschritte aus `assets/audio/sfx/sfx_manifest.json`. Quellbytes der neun GLBs gegen Git und glTF-Header, fünf WAVs zusätzlich gegen Manifest-SHA256 geprüft; frischer Godot-Import. |

Für Marktpersonal und Herbergswirt liegt **keine für diese Rollen freigegebene Figur** im öffentlichen Arbeitsstand vor. Es erscheinen keine Ersatzkörper, unsichtbaren Gesprächspartner oder privat geladenen Darsteller. Geprüft sind zwei **Ortsphasen**, keine sichtbaren NPC-Arbeitsgänge. Zweiter Ort, Einbindung in die Kampagnenkarte, Fold7 und APK sind nicht Teil dieses geprüften Abschnitts.

## Nachspielen und Messwerte

```sh
godot --headless --path prototype --fixed-fps 60 --script res://tests/kalkhof_walk_test.gd
# Ausgabeordner vorher anlegen; benötigt ein Grafikdisplay:
godot --path prototype --rendering-method gl_compatibility --resolution 960x540 \
  --fixed-fps 60 --script res://tests/kalkhof_kamera.gd -- /absoluter/bildordner
```

Godot **4.7.2.stable.official.ed1daf0bf**, Linux. Der Start über die normale Vorwärtseingabe, beide Türen, Innenwand, Rast, Rückweg und Bodenkontakt wurden mit der Spielerkapsel geprüft, ohne sie zu versetzen. **203,98 m** horizontale Strecke, **0** verlorene Bodenkontakte, Höhe **19,60–25,83 m**, Anschlag der Herbergsostwand bei lokal **x = 2,77 m**, Zielabweichung beim Rückweg **0,09 m**. Die beiden Vergleichsbilder verwenden separat dieselbe Spielkamera bei `(434, 25,066, −124)`; sie ersetzen den Lauftest nicht.

| Messung | Ergebnis |
|---|---|
| Geladene Geometrie im Test | 58 Mesh-Nodes, 3 MultiMeshes mit 54 Pflanzen, 145.112 Dreiecke einschließlich instanzierter Vegetation |
| Streaming/Kollision | 33 geladene Terrainsektoren, 1 aktiver Terrainkollider, insgesamt 33 Kollisionsformen |
| Sichtweiten | Häuser 145 m, Waldrandgruppen 115 m, Kamera-Fernfläche 650 m |
| Spielkamera, Mesa llvmpipe | 960 × 540; morgens 146, abends 185 Draw Calls, je 138.906 gerenderte Primitive laut Viewport. Keine Geräte-FPS. |
| Bestehende Wege/Saves | Regionalkarte 134, Terrain 8.937, Hafenreisen inkl. Altsave 37 Prüfungen ohne Assertion-Fehler. Die bestehende Osttor–Steinbruch-Strecke blieb 1.780,79 m ohne Bodenverlust begehbar. Ihr Valdora-Setup meldet weiterhin fehlende Offline-Bakes für Taberna und Fabrica; das ist keine vollständige Valdora-Abnahme. |

**Originalnachweise:** [Godot-Protokoll](evidence/kalkhof/godot.txt), [Morgen](evidence/kalkhof/morgen.jpg), [Abend](evidence/kalkhof/abend.jpg). Übergabebasis `2dfa35d7`, geprüfte neue QA-Basis `d228fe66`, erster auf GitHub gesicherter Gehabschnitt `d55bee7`. Der Draft enthält den vollständigen Ergebnis-Commit.
