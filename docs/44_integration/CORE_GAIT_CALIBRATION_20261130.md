# Quellgebundene Gangkalibrierung – 30.11.2026

Basis: `b5f076a0bb28fa4ee264cb392af72706f90f79f3` (nativer Upper-Fix).
Implementiert in Commit `580e7bee053a2b79a97a031a66e82b4898d127d2`: `prototype/scripts/character_core/locomotion_graph.gd`.
SHA256: `720e529b4f2e361aab3ee6f6c0aed08d2764efe0ee0d137d7767c7ae5d24e7e5`.

## Ursache und enger Umfang

Die drei originalen Militärfamilien verwenden bei normaler Wiedergabe einen Gang von etwa 1,302 m/s beziehungsweise 2,432 m/s. Der vorhandene Graph ordnet diese Clips jedoch Körpergeschwindigkeiten von 1,45 beziehungsweise 3,8 m/s zu. Die Differenz ist real; sie darf weder durch das Zurücksetzen von Kontaktmessankern noch durch herabgesetzte Körpergeschwindigkeiten verschwinden.

Die neue Berechnung gilt nur für `unit_legacy_gladiator`, `unit_legacy_mail_soldier` und `unit_legacy_roman_legionary_segmentata` mit LOD0–3. Andere Figuren erhalten keine unbewiesene allgemeine Umzeitung. Die originalen GLBs, Szene, Kollisionen, Charaktergeschwindigkeiten, Kontaktklassifikation und Qualitätsgates werden dabei nicht verändert.

## Ableitung aus den tatsächlichen Originalen

Die vorhandene Autorenquelle `tools/characters/build_meshy_people.py` definiert die Standphasenfenster 0,56 für March und 0,40 für Run. Diese Angaben dienen ausschließlich der Kalibrierung der nachgewiesenen Originalkurven; sie setzen keine Runtime-Kontaktflags.

Beim einmaligen Graphaufbau liest der Kandidat die tatsächlichen importierten Godot-Animationen mit den nativen, unverändernden Methoden `position_track_interpolate`, `rotation_track_interpolate` und `scale_track_interpolate`. Er setzt die wirkliche Knochenhierarchie aus Restpose und Animationstracks zusammen und bezieht die Modellbasis einschließlich Skalierung ein. Fünf innere Standphasenpunkte pro Fuß werden linear ausgeglichen. Die Laufzeitbonepose oder eine Animatoruhr wird dabei nie geschrieben.

Nur ein endlicher, linearer Fit mit maximal 5 mm Restfehler und übereinstimmenden Fußgeschwindigkeiten wird akzeptiert. Die Geschwindigkeitsabweichung zwischen links und rechts muss unter 2 % liegen; die Richtungen müssen übereinstimmen. Schlägt die bekannte Quellenkalibrierung fehl, wird die Rigkonfiguration abgewiesen. Es wird keine geschätzte Ersatzrate gesetzt.

Aus dem gemessenen Originaltempo folgt die bestehende AnimationNode-Timeline als `Originaldauer / (Körpergeschwindigkeit / Originaltempo)`. Walk, Run und der bisher bereits aus Run abgeleitete Sprint behalten ihre Körpergeschwindigkeiten 1,45 / 3,8 / 5,4 m/s. Der vorhandene AnimationTree bleibt die einzige Wiedergabeuhr.

## Drei voneinander getrennte native/CPU-Nachweise

1. Der vorhandene unabhängige GLB-Sampler wurde auf alle zwölf Originalmodelle erweitert. Die tatsächlichen hierarchischen Rohkurven ergeben March 1,300314–1,300342 m/s und Run 2,431967–2,432057 m/s; maximale Fitresiduen liegen unter 0,723 mm. Vollständige SHA256-Bindungen stehen in `military-raw-gait-calibration.json`.
2. Godots importierte Animationen ergeben March 1,301642–1,301747 m/s und Run 2,432372–2,432503 m/s. Die kleinen Importabweichungen sind der Grund, die reale importierte Kurve statt pauschaler gerundeter Raten zu verwenden. Eingestellte Walkraten: 1,113888–1,113977. Eingestellte Runraten: 1,562177–1,562261. Alle zwölf LODs wurden im echten Graph geprüft; siehe `military-native-gait-calibration.json`.
3. Ein separat instanziertes Originalmodell wurde mit dem nativen AnimationPlayer an denselben Zeiten tatsächlich ausgewertet. Diese unabhängig erhaltenen Fußposen ergeben für alle 24 Gangclips eine maximale Geschwindigkeitsabweichung von nur `0.000000238418579101562` m/s gegenüber der unverändernden Kurvenrekonstruktion; 0 Fehler bei einer Prüfung auf `0.00002` m/s. Dieser reine Quellenvergleich ist ausdrücklich keine Runtime-Kontaktabnahme.

## Gezielte Regressionen

Alle sieben strengen Enginegruppen wurden auf dem Kandidaten neu ausgeführt und bestanden: CharacterCore Phase1 (178/0), Phase2 (117/0), alle zwanzig Meshy-Core-Modelle (1821/0), Upper-Transitionsprüfung aller zwölf Militär-LODs (141398/0, 8508 finale Posen) sowie Equipment Phase2 auf den drei originalen Militär-LOD1-Varianten (je117/0).

Der unveränderte zentrale Runner prüfte jeweils Exitcode, Erfolgsmarker und das Fehlen sämtlicher Engine-/Script-Fehler. Rohlogs und exakte Quellbindungen liegen in diesem Paket. Die Upper-Receipt ist vollständig und verlustfrei komprimiert enthalten.

## Noch getrennt nachzuweisen

Die Kontaktkorrektur des Fußagenten und dieser Graph müssen gemeinsam auf derselben Revision geprüft werden. Die vorherigen sieben Regressionen liefen mit dem ursprünglichen FootPlacement und sind daher keine Behauptung eines bestandenen 15-mm-Sohlengates. Beschleunigung, Bremsen, Zwischenblends, tatsächlicher nativer Sohlenkontakt, Deformation und Sprint sind Bestandteil der noch gemeinsam zu bewertenden Messung. Ein gescheiterter Sprint- oder Kontaktwert bleibt ein Releaseblocker. Die vollständigen Plattformpipelines und die reale Android-Abnahme bleiben ebenfalls ausstehend.

## Dauerhafte Regression

`prototype/tests/core_gait_calibration_test.gd` übernimmt den tatsächlich ausgeführten unabhängigen nativen Quellenvergleich und prüft zusätzlich die wirklichen AnimationNode-Timelines an allen zwölf Blendpunkten jedes Modells. Alle drei Turn-Punkte sowie Run und Sprint müssen das original gemessene Gangtempo mit der tatsächlichen Körpergeschwindigkeit verbinden. Eine feste ungeprüfte Rate 1,0 oder eine pauschale gerundete Militärrate wird so erkannt. Ein unverändert gebliebener Frontier-Adapter kontrolliert den begrenzten Quellenumfang.

Die dauerhafte Erweiterung wurde nach dem Executorreset selbst mit Godot `4.7.2.stable.official.ed1daf0bf` ausgeführt: **555 Prüfungen, 24 native Originalclips, null Fehler**, Exitcode 0 und keine Engine-/Script-Fehler. Alle 108 betroffenen Gang-/Turn-/Sprintpunkte der zwölf Originalmodelle wurden gemessen; die größte Abweichung zwischen unabhängig beobachtetem Originalgang × tatsächlicher Graphgeschwindigkeit und dem jeweiligen Blendpunkt beträgt `0.0000006246413502` m/s. Die unprofilierte Frontier-Kontrolle blieb unverändert. Test-SHA256: `4a4426f74caf5053eeebb35aecd909a4cbdafcbadb5e9e466d1545af67cc06f3`.

Die [vollständige Receipt](evidence/core_gait_calibration_20261130/gait-calibration.json), das [komprimierte Rohlog](evidence/core_gait_calibration_20261130/gait-calibration.log.gz) und die [Quellbindung](evidence/core_gait_calibration_20261130/source_binding.json) dieser neuen Ausführung liegen dauerhaft neben diesem Bericht. Der Test lief in der gemeinsamen kleinen Modellfixture mit den tatsächlichen Originalbytes; dies ist keine vollständige Plattform-, Kontakt- oder APK-Abnahme. Der gleichzeitig ergänzte unabhängige Kontakt-Test meldet weiterhin echte Fehler und bleibt gesperrt.

```sh
python tools/check_prototype.py --godot godot --only character_gait_calibration --report /tmp/imperathen-gait-calibration
```

Die Qualitätsschwellen des Motion-Gates bleiben unangetastet. Die numerische 20-µm/s-Übereinstimmung des Quellenvergleichs ist keine Lockerung einer Kontakt-, Übergangs- oder Geschwindigkeitsgrenze.
