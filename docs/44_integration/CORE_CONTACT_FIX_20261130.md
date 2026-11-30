# CharacterCore: native Kontaktkorrektur vom 30.11.2026

## Ergebnis und genaue Quellenbindung

Der abschließende unabhängige Flachboden-Kontakttest besteht auf allen **zwölf unveränderten militärischen Originalmodellen**: **12.068 Assertions, null Fehler, 10.800 beobachtete finale native Posen**. Pro Modell wurden zuvor 90 Aufwärmframes ausgeführt. Der Test umfasst Stillstand, Gehen mit 1,45 m/s, Laufen mit 3,8 m/s, Sprint mit 5,4 m/s und Abbremsen. Das ist eine gezielte technische Kontaktregression, keine vollständige Release- oder Gerätefreigabe.

Die tatsächlich geprüften Quellen sind:

| Datei | SHA256 |
|---|---|
| `foot_placement.gd` | `9e25ea712a245554a3a8bc778a960ebc8601acde4f6be11dd5d978885d36409c` |
| `foot_alignment_modifier.gd` | `b4a06a02f496cbaaeb5bf95012a936d22bcbea2b84dd23f59aab1c6df3460547` |
| `locomotion_graph.gd`, getrennte Upper-/Retiming-/Phasenkorrektur | `be8887a338141b055c20c1955e8a00ff5cbb89e546eb5d73233dfbc8c7434c85` |
| `character_core.gd`, getrennte Stufenkorrektur | `45292630f1480931fc504580a017e297a4dea1532d649499be7c13be249d7516` |
| `motion_skin_measurement.gd`, bestehende unabhängige Skin-Berechnung | `2358f8ce00d164be90bd6e363dbe84ac064f130baf9ca1248ce13d294477ac12` |
| `core_contact_test.gd`, neue Regression | `cf1fffbf86e6411452b65651421a85e30cb9892330fec0ed9b0cd84cb56e53f3` |

Die Einzelwerte, Modell-SHA256, Kontaktzeiten und tatsächlichen AnimationTree-Uhren stehen in `evidence/core_contact_20261130/final_twelve_lod_contact.json`. `final_twelve_lod_contact_full.json` enthält zusätzlich die vollständigen Extremwert-Zeugen. Sein SHA256 steht im kompakten Receipt. Das unveränderte Engineprotokoll liegt daneben als `final_twelve_lod_contact.log`.

## Tatsächliche Ursachen und Reparaturen

### Mitbewegte Ziele und versetzte Standanker

Die FootTarget-Marker sind Kinder des bewegten CharacterBody. Die alte Glättung ihrer bereits mitbewegten globalen Position zurück zum Weltkontakt fügte die Körperverschiebung ein zweites Mal hinzu. Außerdem versetzte die alte Verriegelung einen Kontaktanker bei mehr als 24 cm Probe-Abstand, obwohl der Kontakt weiterhin als verriegelt gemeldet wurde.

Der korrigierte Pfad hält einen fortgesetzten Kontakt in Weltkoordinaten und übergibt das tatsächliche Ziel unmittelbar an die vorhandenen nativen TwoBoneIK3D-Solver. Beim realen Lösen wird der verbleibende horizontale Versatz aus der letzten nativen Fußposition ausgeblendet; die originale vertikale Anhebung bleibt erhalten. Ein erforderlicher gemeinsamer Beckendrop wird unmittelbar erfüllt, während nur die spätere Entlastung geglättet wird. `maximum_plant_drift` bleibt als unbenutzter Legacy-Export erhalten, weil die vorhandene Szene ihn serialisiert; er erlaubt keine heimliche Versetzung eines weiter bestehenden Kontakts.

### Fußrotation nach nativer IK

Die nativen Bein-Solver verändern Elternrotationen der Fußknochen. Die bisherige Ausrichtung nur während verriegelter Kontakte ließ den schwingenden Fuß diese korrigierte Beinrotation übernehmen. Dadurch konnten Zehen trotz richtigem Knöchelziel in den Boden gelangen.

FootAlign erhält nun die tatsächliche vor der IK animierte Weltbasis. Im Schwung bleibt die originale Fußneigung erhalten; im Stand wird sie zur gemessenen Bodennormale ausgerichtet. Die Regression vergleicht beide echten Schlussposen und beobachtet zusätzlich die tatsächlich geskinnten Sohlenpunkte.

### Vorzeitige Freigabe eines noch aufliegenden Fußes

Eine erste Teilkorrektur gab vorwärts zurückgeführte Füße anhand der horizontalen animierten Knöchelbewegung frei. Das war nicht ausreichend: Während der Mischung verschiedener Gangphasen kann sich diese Knöchelposition schon vorwärts bewegen, während die wirkliche Sohle weiterhin aufliegt. Ein ausschließlich nach `grounded && locked` gefilterter Messkanal blendete dann tatsächliches Rutschen aus.

Der endgültige Pfad erhält den Standkontakt, bis ein wirklicher originaler oder vorhandener Drehschritt-Hub die unveränderte physische Kollisionsmarge überschreitet. Ein horizontaler Richtungswechsel allein ist keine Abhebeentscheidung. Weder das Stützband noch die Qualitätsgrenze wurde dafür verändert.

### Gegenphasige Run-/Sprint-Mischung

Die echte Problemstelle lag im elften Sprintframe: Der Run-Blendpunkt war bei 0,035275650 s von 0,460895298 s, also normierter Phase 0,07654. Der Sprint-Blendpunkt war bei 0,183333333 s von 0,324333728 s, also Phase 0,56526. Die beiden Instanzen derselben ursprünglichen Run-Quelle wurden nahezu gegenphasig gemischt. Nach Erhalt des tatsächlichen Standkontakts entstand dadurch eine zu lange Stützphase; die beabsichtigte Knöchelposition lag 140,513375 mm außerhalb der erreichten Position. Die vorhandenen 18 cm maximale Beckenabsenkung waren bereits ausgeschöpft.

Der getrennte Graph-Fix setzt für die tatsächlich quellengeprüften drei militärischen Familien Godots nativen `SYNC_MODE_CYCLIC_MUTABLE`. Die vorhandenen direkten `AnimationNodeAnimation`-Punkte haben feste eigene Timelines. Der native Graph hält ihre normierten Phasen zusammen und bestimmt die Zyklusdauer aus den aktiven Gewichten; ein allein aktiver Punkt behält seine kalibrierte Kadenz. Es gibt keinen zusätzlichen Uhrtreiber und keine Änderung der Originalclips oder Körpergeschwindigkeiten. Andere Familien wurden nicht ohne Quellprüfung umgestellt. API-Referenz: [Godot 4.7 AnimationNodeBlendSpace2D](https://docs.godotengine.org/en/4.7/classes/class_animationnodeblendspace2d.html).

### Unterschiedliche Sohlenhöhe eines vereinfachten LODs

Die erste vollständige Zwölf-Modell-Prüfung nach dem Phasenfix blieb korrekt rot: Segmentata-LOD3 links schwebte im Stillstand und in jeder Stützphase konstant 2,671621 mm über der Fläche. Rechts lag die Sohle bei 0 mm. Der bisherige modellweite Bodenoffset richtet die niedrigste Sohle aus; die vereinfachte linke Geometrie endet jedoch etwas höher. Eine aus der Knöchel-Resthöhe abgeleitete gemeinsame Bodenannahme reicht dafür nicht.

FootPlacement bestimmt nun einmal beim Binden den tatsächlichen tiefsten Restpunkt je Fuß aus den unveränderten Skinvertices, deren vollständigen Bindtransformationen und Gewichten. Dieser geometrische Offset korrigiert das Boden-Knöchelziel. Die ursprüngliche animierte Knöchelhöhe bleibt eine getrennte Schwungreferenz. Weder Meshvertices noch Knochenruhen oder Clipkurven werden verändert. Im kontrollierten LOD3-Folgelauf liegt die linke Standsohle bei −0,000035 mm, also innerhalb numerischer Rundung auf der Fläche, und besteht dieselben Support-, Hub-, Geschwindigkeits- und Penetrationsbedingungen.

## Unabhängige Messung und unveränderte Grenzen

Die Messung wertet wirkliche Originalvertices, Skin-Gewichte, Bindtransformationen und finale native Knochenposen aus. Die geometrische Stützgruppe entsteht allein aus ihrer Weltposition gegenüber der realen Oberseite der Testkollision. Ihre positive Höhentoleranz ist unverändert `CharacterBody3D.safe_margin = 0.001 m`; produktive `grounded`-/`locked`-Flags werden dafür nicht verwendet. Das vollständige 2-cm-Nahbodenband und der bisherige verriegelte Teilkanal werden daneben gesondert berichtet. Nähe allein ist damit nicht als tragender Kontakt ausgegeben.

Beide Füße müssen mindestens ein Viertel jeder Phase tatsächlich stützen und mindestens sechs aufeinanderfolgende Stützframes erreichen. In jeder Gangphase müssen beide wirkliche Sohlenhübe über 2 cm zeigen. Kontinuitätsanker werden bei einem Kommandowechsel nicht zurückgesetzt. Eine niemals oder nur kurz verriegelnde Laufzeit kann den Test nicht mit künstlichen Nullwerten bestehen.

Getrennte Negativkontrollen verschieben die wirkliche Figur nach den positiven Messfenstern um 25 mm seitwärts und 20 mm nach unten. Die unabhängige Messung erkennt den tatsächlichen Stützversatz beziehungsweise die echte Penetration. Dafür werden keine Messwerte oder Kontaktflags überschrieben; die positiven Kontinuitätsanker bleiben unberührt.

| Messgröße über alle zwölf Modelle | Tatsächliches Maximum | Bestehende Grenze |
|---|---:|---:|
| Unabhängiger geometrischer Stützversatz | 0,0000700951 m | 0,015 m |
| Alter `grounded && locked`-Teilkanal | 0,0073235529 m | 0,015 m |
| Tatsächliche Sohlenpenetration | 0,0000693970 m | 0,010 m |
| Gelenkgeschwindigkeit | 10,063026 m/s | 12 m/s |
| Gelenkwinkelgeschwindigkeit | 1.442,653364 Grad/s | 2.400 Grad/s |
| Bein-/Rigsegmentfehler | 0,0000006855 m | 0,005 m |
| Abweichung vom beabsichtigten Knöchelziel | 0,0000011079 m | 0,040 m |

Die Grenzen stehen in `tools/motion_quality_gate.py`, `RIG_LIMITS`, `FAMILY_LIMITS["human"]` und dem bestehenden `meshy_character_core_test.gd`. Eine anfängliche Diagnoseangabe von 30 mm für menschlichen Sohlenversatz war falsch. Maßgeblich bleiben 15 mm. Kein Test oder Grenzwert wurde entfernt beziehungsweise gelockert.

## Kontrollierte Fehlerreproduktion

| Geprüfter Stand | Reproduzierter Befund |
|---|---|
| Erste Foot-Teilkorrektur `66cff937…`, Graph `720e529…` | Unabhängiger Stützversatz Gladiator0: Gehen 118,936 mm; Sprint 595,831 mm; Stop 206,886 mm. Der verriegelte Teilkanal allein zeigte nur Mikrometer. |
| Nur reale Hubfreigabe, Graph weiterhin `720e529…` | Tatsächliches Rutschen beseitigt, aber Sprint-Knöchelziel 140,513 mm außerhalb der erreichten Position; weiterhin rot. |
| Reale Hubfreigabe plus nativer Phasenfix `be8887…` | Gladiator0 1.013/0; im vollständigen Zwölf-Modell-Lauf ausschließlich fehlender linker geometrischer Support bei SegmentataLOD3. |
| Zusätzlich tatsächlicher je-Fuß-Sohlenoffset, endgültiger Foot `9e25ea…` | Alle zwölf Originalmodelle 12.068/0, mit unveränderten unabhängigen Grenzen und körperlichen Negativkontrollen. |

Die getrennten Baseline- und Kandidaten-Receipts stehen im gleichen Evidence-Verzeichnis. `twelve_lod_contact.json` ist die ältere 7.200-Frame-Diagnose: Ihr damaliger Kontaktwert betrifft nur den verriegelten Teilkanal und ist ausdrücklich keine unabhängige allgemeine Kontaktfreigabe. Die erste Sicherung dieser Teilkorrektur ist GitHub-Commit `14be252a42fef465b00c42a8b2315c6fa5498c96` auf `fix/core-contact-recovery-20261130`. Ihr Parent `d680784…` enthielt die spätere Graph-Kombination noch nicht. Die damaligen großen Frame-Dateien gingen beim Executor-Neustart verloren; das bereits geschriebene kompakte Receipt blieb erhalten. Die damaligen beiden Runtime-Dateien und der Recorder wurden anhand ihrer zuvor gespeicherten SHA256 bitgleich rekonstruiert. Die jetzigen vollständigen Receipts sind dauerhaft im Repository abgelegt.

## Reproduktion

Voraussetzungen sind die echten Original-Asset-Importe, die vorhandene CharacterCore-/Equipment-Szene und Godot 4.7.2. Im Projekt:

```sh
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --fixed-fps 60 --script res://tests/core_contact_test.gd -- --receipt=/absolute/path/contact.json
```

Ohne Filter werden die drei Familien `unit_legacy_gladiator`, `unit_legacy_mail_soldier` und `unit_legacy_roman_legionary_segmentata` mit jeweils LOD 0 bis 3 geprüft. Für eine isolierte Gegenprobe können `--family=unit_legacy_gladiator --lod=0` ergänzt werden. Erfolgmarker ist `CORE_CONTACT_PASS`; fehlerhafte Assertions ergeben Exitcode 1. `core_contact_trace.gd` bleibt ein ergänzender Diagnose-Recorder, dessen Abschlussmarker keine Qualitätsfreigabe ist.

## Verbleibende Abnahmegrenzen

Die separate Frontier-Adapterprüfung hatte tatsächliches Rutschen und Stufenpenetration gefunden. Eine militärische Flachbodenprüfung gibt diese Fälle nicht frei; der erneute reale Adapterlauf auf demselben endgültigen Quellenstand bleibt erforderlich. Ebenso müssen die übrigen Core-/Upper-/Equipment-/Bewegungsprüfungen auf identischen Hashes bestehen. Pipeline, vollständiger APK-Build, reale Gerätesichtprüfung und Langzeitlast sind getrennte Nachweise.

Ein in der Welt stillstehender Stützfuß bewegt sich bei 5,4 m/s Körpergeschwindigkeit regulär um 90 mm pro 60-Hz-Tick relativ zum Rig. Das rohe Rigraum-Erstbilddelta darf deshalb nicht als hinreichender Nachweis einer zeitlichen Diskontinuität ausgegeben werden. Dieser Test berichtet es zusammen mit dem tatsächlichen Rootfortschritt, ohne die bestehende 60-mm-Übergangsgrenze zu erhöhen oder den vollständigen Übergangstest zu ersetzen. Die getrennte Recorderkorrektur und deren endgültige Abnahme gehören zum gemeinsamen Integrationsstand.
