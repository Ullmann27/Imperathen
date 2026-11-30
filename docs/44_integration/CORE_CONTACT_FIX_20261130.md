# CharacterCore: native Kontaktkorrektur vom 30.11.2026

## Status und genaue Bindung

Diese Sicherung enthält das **bitgenau getestete** FootPlacement-/FootAlign-Paar und den zugehörigen Diagnose-Recorder. Der formale neue CI-Regressionstest befindet sich noch in Arbeit. Weder dieser Recorder noch sein Exitcode ersetzt den vollständigen Bewegungs-, Plattform- oder Geräte-Gate.

Getestet wurde die Kombination:

| Datei | SHA256 |
|---|---|
| foot_placement.gd | 66cff93712fc591c9aba0fdc8742f111e1a43ac3790aa8e5ada4f633ced878de |
| foot_alignment_modifier.gd | b4a06a02f496cbaaeb5bf95012a936d22bcbea2b84dd23f59aab1c6df3460547 |
| locomotion_graph.gd, getrennte Upper-/Retiming-Reparatur | 720e529b4f2e361aab3ee6f6c0aed08d2764efe0ee0d137d7767c7ae5d24e7e5 |
| core_contact_trace.gd | 7097eb264bfbe44fe9dbc393361f935782ad32a969e06f116b9de7c498ee9dc1 |

Die Sicherungsbasis d680784f82e721242ed079dd3d9e6c80c18232c1 enthält den getrennten Retiming-Folgefix noch nicht. Ergebnisse dieser getesteten Kombination dürfen deshalb nicht als Prüfung der Sicherungsbasis allein ausgegeben werden.

## Tatsächliche Ursachen und Änderungen

Die FootTarget-Marker sind Kinder des bewegten CharacterBody. Eine Glättung ihrer bereits mitbewegten globalen Position zurück zum Weltkontakt fügte die Körperverschiebung ein zweites Mal hinzu. Gleichzeitig versetzte die alte Verriegelung den Kontaktanker bei mehr als 24 cm Probe-Abstand, obwohl der Kontakt weiterhin als verriegelt gemeldet wurde. Die höhenbasierte Entscheidung hielt darüber hinaus erhebliche Teile der echten Schwungkurve fest.

Der korrigierte Pfad hält einen fortgesetzten Kontakt in Weltkoordinaten. Er erkennt vorwärts zurückgeführte Füße in Körperkoordinaten und respektiert beim tatsächlichen Abheben die unveränderte physische Kollisionsmarge. Diese Laufzeitentscheidung ändert keinen Qualitätstest. Beim Lösen wird ein verbleibender horizontaler Weltversatz aus der letzten nativen Fußposition ausgeblendet; die originale vertikale Anhebung bleibt unmittelbar erhalten. Ein notwendiger gemeinsamer Beckendrop wird rechtzeitig erfüllt, während nur seine spätere Entlastung geglättet wird.

Die nativen Bein-IK-Solver verändern außerdem Elternrotationen der Fußknochen. Die bisherige Ausrichtung nur während verriegelter Kontakte ließ den schwingenden Fuß deren korrigierte Beinrotation übernehmen; trotz korrektem Knöchelziel drangen dadurch Zehen in den Boden ein. FootAlign erhält nun die tatsächliche vor der IK animierte Weltbasis. Im Schwung bleibt die originale Fußneigung erhalten, im Stand wird sie zur gemessenen Bodennormale ausgerichtet.

Originalmodelle, Originalanimationen, Körpergeschwindigkeiten und die numerischen Qualitätsgrenzen wurden dabei nicht verändert. Der ergänzende Graph-Fix kalibriert separat die ursprünglichen Gangkurven an den vorgesehenen Körpergeschwindigkeiten.

## Gemessene Ergebnisse

Godot 4.7.2, drei unveränderte militärische Meshy-Familien mit jeweils vier LODs, je 600 beobachtete finale native Posen nach Aufwärmung: **7.200 Schlussposen**. Der bestehende Skin-Sampler wertete wirkliche Originalvertices, Skin-Gewichte, Bindtransformationen und die finale native Pose aus. Kontinuitätsanker bestanden auch über Kommandowechsel fort. Kein Messanker wurde wegen eines internen Zielwechsels zurückgesetzt.

| Messgröße über alle zwölf Modelle | Tatsächliches Maximum | Bestehende Grenze |
|---|---:|---:|
| Gelenkgeschwindigkeit | 6,314158 m/s | 12 m/s |
| Gelenkwinkelgeschwindigkeit | 899,928923 Grad/s | 2.400 Grad/s |
| Geometrischer Sohlenversatz | 0,007539825 m | 0,015 m |
| Sohlenpenetration | 0,001526875 m | 0,010 m |

Die verbindlichen Grenzen stehen in `tools/motion_quality_gate.py`, `RIG_LIMITS` und `FAMILY_LIMITS["human"]`. Eine anfänglich im Diagnosevergleich verwendete 30-mm-Angabe war für menschlichen Sohlenversatz falsch. Die unveränderten Messwerte wurden gegen die tatsächliche 15-mm-Grenze erneut ausgewertet; alle zwölf Modelle bestehen auch diese strengere maßgebliche Grenze.

Die unmodifizierte Gladiator-LOD0-Vergleichsprobe reproduzierte 0,864482 m Kontaktversatz beim Gehen und 1,919362 m beim Laufen. Ein getrennter Lauf mit ausschließlich Retiming und ursprünglicher FootPlacement-Kette blieb ebenfalls fehlerhaft; er ersetzt die Kontaktkorrektur nicht.

Das erhaltene JSON enthält die damaligen Quellhashes, Einzelmaxima, Befehle und Ergebnisse. Die großen per-Frame-Dateien lagen in /mnt/data und gingen beim erneuten Executor-Neustart verloren. Das bereits geschriebene kompakte Receipt blieb erhalten. Die beiden Runtime-Dateien und der Recorder wurden danach aus der verifizierten ursprünglichen GitLab-Datei und den protokollierten Änderungen rekonstruiert; ihr SHA256 ist exakt identisch zu den gespeicherten Hashes der ausgeführten Läufe.

## Reproduktion

Der Recorder benötigt den vollständigen Original-Asset-Import, die echte CharacterCore-/Equipment-Szene und den vorhandenen Skin-Sampler:

```sh
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --fixed-fps 60 --script res://tests/core_contact_trace.gd -- --skin --family=unit_legacy_gladiator --lod=0 --output=/absolute/path/contact.json
```

Die übrigen Familien heißen `unit_legacy_mail_soldier` und `unit_legacy_roman_legionary_segmentata`, jeweils LOD 0 bis 3. Der Recorder meldet abgeschlossene Aufzeichnung; seine Ausgabe muss anschließend gegen den bestehenden Vertrag geprüft werden.

## Offene Abnahme

Der neue dauerhafte Regressionstest muss reale Sohlenpunkte, ausreichende Stützdauer beider Füße, tatsächliche freie Hubphasen sowie echte geometrische Negativkontrollen für Rutschen und Eindringen prüfen. Er ist hier noch nicht als fertig oder bestanden ausgewiesen.

Die Sprint-Untersuchung hat außerdem einen Referenzraumkonflikt der bisherigen Übergangsmessung sichtbar gemacht: Ein in der Welt stillstehender Stützfuß bewegt sich bei 5,4 m/s Körpergeschwindigkeit um 90 mm pro 60-Hz-Tick relativ zum Rig. Ein rohes Rigraum-Erstbilddelta kann diesen regulären Fortschritt als Verletzung der 60-mm-Sprunggrenze melden. Die Grenze darf deshalb nicht erhöht werden. Physischer Weltkontakt, tatsächlicher Rootfortschritt und eine sauber definierte zeitliche Übergangsdiskontinuität müssen getrennt belegt werden. Der vollständige Release-Gate bleibt bis zur geklärten Gesamtmessung und den übrigen Abnahmen offen.
