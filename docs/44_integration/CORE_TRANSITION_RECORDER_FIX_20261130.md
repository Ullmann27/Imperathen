# CharacterCore-Übergangsrecorder: Fortschritt und Diskontinuität

Stand 30.11.2026. Dieser Fix ändert ausschließlich die Beobachtung eines Übergangs. Keine Figurengeschwindigkeit, Pose, Animation, Physik, Kontaktbedingung oder Gategrenze wird geändert. Die bestehenden 0,06 m und 20° bleiben verbindlich.

## Belegter Recorderfehler

`motion_core_observer.gd` verwendete bisher beim ersten Sample eines Kommandos den Betrag `|Pose_neu − Pose_alt|` als `max_transition_position_jump_m`. Die tatsächliche Rootbewegung wurde daneben berichtet, aber der bereits kontinuierliche Rigraumfortschritt wurde nicht berücksichtigt. Die frühere Receiptbeschreibung nennt diesen Algorithmus ausdrücklich; die neue Definition wird daher dokumentiert und nicht stillschweigend ausgetauscht.

Ein in der Welt feststehender Fuß bewegt sich relativ zu einem mit 5,4 m/s voranschreitenden Körper in jedem 60-Hz-Tick um 0,09 m. Das ist bereits ohne irgendeinen Kommandowechsel größer als die 0,06-m-Diskontinuitätsgrenze. Die neue Weltkontaktkorrektur hat diesen Referenzraumfehler in tatsächlich gesperrten Stützphasen sichtbar gemacht: Die dort beobachteten Sohlen bleiben an der Weltposition, während die Rigposition regulär weiterwandert. Diese Beobachtung erklärt den Recorderfehler; sie ist keine Freigabe aller physischen Kontaktphasen. Ein zusätzlicher unabhängiger Kontakt-Test meldet weiterhin Gleiten in anderen echten Bodenkontaktfenstern.

Der alte Recorder besitzt auch ein Gegenbeispiel in der anderen Richtung: 0,09 m regulärer Rigraumfortschritt und ein zusätzlicher entgegengesetzter Sprung von 0,07 m ergeben nur 0,02 m Rohdelta. Die alte Definition übersieht dadurch einen echten Sprung über dem Grenzwert.

## Neue, ausdrücklich begrenzte Definition

Für dieselbe Knochenhierarchie werden zwei tatsächliche Posen vor dem Kommando und die erste tatsächliche Pose danach benötigt. Drei aufeinanderfolgende physikalische Framekennungen bei 60 Hz belegen gleiche Zeitabstände. Die vorherige lokale Geschwindigkeit sagt genau einen weiteren Tick vorher:

`erwartet = vorher + (vorher − vorvorher)`

`zusätzlicher Übergangssprung = |nachher − erwartet|`

Für Rotationen wird entsprechend die vorherige Quaternionbewegung um genau einen gleichen Tick fortgesetzt. Die Abweichung des tatsächlichen ersten Ergebnisses davon wird mit den unveränderten 20° verglichen. Es wird kein gemittelter Fehler und kein modellabhängiger höherer Grenzwert verwendet.

Alle drei tatsächlich ausgewerteten Rigposen, ihre Physikframekennungen, Rohdelta und tatsächlicher Rootfortschritt bleiben im Receipt erhalten. Normale Gelenkgeschwindigkeiten, Sohlenkontakt, Penetration, Deformation und Loop-Nähte werden weiterhin unabhängig und unverändert geprüft. Ein sprunghafter neuer Bewegungsverlauf kann weiterhin scheitern; die Ein-Tick-Fortsetzung ist kein Freibrief für unbegrenzt hohe Beschleunigung.

Fehlende Posen, unterschiedliche Skelettgrößen, doppelte oder ausgelassene Frames, falscher Tickabstand und nicht endliche Werte führen zu Fehlern und `null`-Messwerten. Eine unvollständige Historie wird niemals als Sprung von null Metern ausgegeben.

## Unabhängige Kontrollen

Die neue kleine `motion_core_transition_test.gd`-Fixture bewegt einen echten CharacterBody3D mit 5,4 m/s auf einer tatsächlichen CollisionShape. Ein kontrollierter nativer Skeleton-Knochen bleibt dabei zunächst an einer festen Weltposition. Anschließend werden ausschließlich in dieser diagnostischen Fixture reale zusätzliche Knochenversätze eingespritzt; Produktionsassets oder Animationen werden nicht verändert.

| Kontrolle | Bisheriges Rohdelta | Zusätzliche Diskontinuität | Erwartung |
|---|---:|---:|---|
| Kontinuierlicher Fortschritt, Weltanker bleibt fest | 0,09 m | 0 m | Zulässig |
| Zusätzlich 0,07 m entgegen dem Rigfortschritt | 0,02 m | 0,07 m | Weiterhin gesperrt |
| Zusätzlich 0,07 m in Richtung des Rigfortschritts | 0,16 m | 0,07 m | Weiterhin gesperrt |
| Zusätzliche Drehung um 25° bei regulär 5°/Tick | 30° | 25° | Weiterhin gesperrt |
| Fehlende oder zeitlich ungleiche Historie | Kein gültiger Messwert | `null` und Fehler | Gesperrt |

Die native Kontrolle wurde mit Godot `4.7.2.stable.official.ed1daf0bf` tatsächlich ausgeführt: **30 Prüfungen, null Fehler**, keine Engine-/Script-Fehler. Gemessen wurden 0,090000153 m Rohfortschritt bei 0 m zusätzlicher Diskontinuität; beide absichtlich eingespritzten 0,07-m-Sprünge ergaben jeweils 0,069999993 m zusätzliche Diskontinuität und blieben oberhalb 0,06 m. Die eingespritzte Rotation ergab 24,999964° und blieb oberhalb 20°. Alle fünf ungültigen Historien-/Datenkontrollen lieferten Fehler und `null` statt einer Nullmessung.

Die kleine Testumgebung enthält keine Modellassets. Die statischen Produktionsfunktionen wurden byteidentisch in ein temporäres RefCounted-Modul übernommen; ausschließlich der Test-Preload wurde auf dieses Modul umgeleitet. SHA256 des unveränderten Funktionsfragments: `b836da98d0a8758d30652cc4b9c6de0efd3326530d14219f72b3dd9fa9893f23`. Der gesamte Observer-Quelltext ist mit SHA256 `e7390883f9d7ee1c8d967de3b4bf85c1acf2f3d09ff1ef3a357c2e06434dec7d` gebunden. Diese Ausführung bestätigt den nativen Algorithmus und die unabhängigen Kontrollen; sie ersetzt nicht die noch notwendige Ausführung des vollständigen Core-Recorders im gemeinsamen Modellprojekt. Der erste Kontrollentwurf traf noch die anfängliche Kapsel-Bodenkorrektur. Die endgültige Fixture lässt die echte bewegte Kapsel vor der konstanten Kontrollserie auspendeln, ohne eine Test- oder Gategrenze zu verändern.

Anschließend wurde derselbe vollständige Test ohne Preloadumleitung im gemeinsamen nativen Modellprojekt mit dem tatsächlichen vollständigen `motion_core_observer.gd` erneut ausgeführt: **30 Prüfungen, null Fehler**, Exitcode 0 und keine Engine-/Script-Fehler. Damit sind auch die Produktionsklasse und ihre realen Preload-Abhängigkeiten nativ geprüft. Test-SHA256: `be7bf23c89f977fa0ace33bdff4a9da5f9b413e85f5d2934e9eaa01c2e4cbce4`. Diese kontrollierte Regression ist weiterhin keine Abnahme der vollständigen neun Produktionskommandos oder sämtlicher Modellfamilien.

Die vollständige neue [Rohreceipt](evidence/core_transition_recorder_20261130/transition-controls.json), das [Engineprotokoll](evidence/core_transition_recorder_20261130/transition-controls.log) und die [Quellbindung](evidence/core_transition_recorder_20261130/source_binding.json) liegen dauerhaft neben diesem Bericht. Der ältere kleine Extraktionslauf bleibt zusätzlich im Arbeitsnachweis erhalten. Der neue gemeinsame Motion-Lauf ist zwingend: Ältere Receipts mit der vorherigen Definition werden nicht umgedeutet oder als bestanden bezeichnet.

## Änderungen und Freigabeumfang

`motion_core_measurement.gd` erhält die letzten zwei echten Warm-up-Posen und führt diese Historie zwischen den tatsächlichen Kommandos weiter. `motion_core_observer.gd` benötigt die vollständige Historie und bewahrt sämtliche Rohdaten. Der kleine Kontrolltest prüft positive und negative Fälle getrennt.

Der numerische Motion-Gate selbst bleibt unverändert. Der Fix betrifft nur den CharacterCore-Recorder; andere Messadapter und sämtliche noch offenen Geräte- oder Renderabnahmen erhalten dadurch keine automatische Freigabe. Godot-Architect-Prüfung: keine Runtimeautorität geändert. Bug-Hunter-Prüfung: falscher positiver und falscher negativer Übergangsbefund mit Gegenbeispielen isoliert. Lead-Integrator-Prüfung: vollständige native Neuausführung und neue Quellbindung vor Abnahme erforderlich.
