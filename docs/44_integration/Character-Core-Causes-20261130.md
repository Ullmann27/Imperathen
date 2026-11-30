# CharacterCore: Kontakt- und UpperBody-Ursachenprüfung

Stand: 30.11.2026. Dieser Bericht wertet bestehende native Messungen und die tatsächlich verwendete GLB aus. Er enthält keine Laufzeitreparatur und keine neue Engineprüfung. Der eingefrorene Quellstand bleibt unverändert.

## Ergebnis und Reichweite

Die großen Fußkontaktabweichungen und die UpperBody-Sprünge sind in der vorliegenden nativen Probe real gemessen. Die Prüfung findet keinen Beleg dafür, dass sie allein durch einen falschen Messzeitpunkt oder einen vertauschten Koordinatenraum entstehen. Die Diagnose trennt drei Sachverhalte:

1. **UpperBody:** Der native Übergang Work → Block entspricht bis auf Gleitkommarundung exakt dem Wechsel zwischen den Endposen der Originalclips. Der bestehende Graph ersetzt den Upper-Clip ohne expliziten Neustart seiner Zeitachse und ohne Überblendung zwischen zwei Upper-Clips. Diese beiden fehlenden Mechanismen sind getrennt zu behandeln.
2. **Gehen und Laufen:** Die tatsächlich gebundene Gladiatorquelle ist bei Originalabspielgeschwindigkeit auf ungefähr 1,302 beziehungsweise 2,432 m/s Standphasenbewegung ausgelegt. Der Core verwendet an seinen Geh-/Laufpunkten 1,45 beziehungsweise 3,8 m/s bei unveränderter Cliprate. Zusätzlich klassifiziert sein höhenbasierter Fußkontakt sehr große Teile der Originalkurve als gepflanzt. Die interne Verriegelung kann ihren Anker bei weiter bestehendem Kontakt versetzen.
3. **Ergebniszuordnung:** Identische 0,514995 m in den späteren stationären Kommandos bedeuten eine fortgesetzte Kontakt-Episode. Sie belegen nicht vier zusätzliche voneinander unabhängige Rutschbewegungen. Die fortgesetzte Kontaktverletzung selbst darf dadurch nicht verschwinden.

Die relative Beteiligung von Cliprate, Kontaktklassifikation, Verriegelungswechsel, Zielglättung und Reichweitenbegrenzung am gesamten Rutschen ist mit den vorhandenen Aufzeichnungen noch nicht isoliert. Dafür ist anschließend eine begrenzte native Zustandsaufzeichnung erforderlich. Für Work → Block fehlt außerdem die direkte Zeitachsenaufzeichnung genau am Übergang; der Endposenvergleich liefert dafür bereits einen sehr starken unabhängigen Beleg.

## Quellbindung und vorhandene Belege

Die ursprüngliche native Probe nennt Basiscommit `e651910b48ad314c94a16dfe3539c4ecd1b214ed` sowie vor und nach dem Lauf denselben Quellfingerprint:

`5376ad76b9216dc1f2861bb240007b476538e38a3ae549426ea316779da29b6e`.

Bei dieser Ursachenprüfung steht der lokale Checkout auf `9eec9d9a05191fee65881306d1ff0853911ba3da`. **Alle 13 im ursprünglichen nativen Receipt gebundenen Quell-SHAs stimmen weiterhin exakt überein.** Der ältere Receipt wird weder umdatiert noch als neu ausgeführter Lauf dieses späteren Commits ausgegeben.

Arbeitswurzel: `/home/agent/imperathen_nullstand_20261130`.

Vorhandene native Belege liegen unter `/home/agent/imperathen_checks_20261130/motion/`:

- `additional-native.json`: Einzelmessungen, tatsächliche Runtimekommandos, native Loop-Beobachtungen und Quellenbindungen.
- `additional-native-receipt.json`: ursprünglicher Befehl, Basiscommit, Dauer, Exitcode und unveränderte Quellhashes.
- `additional-native-summary.json` und `additional-native-gate.json`: Zusammenfassung und fehlgeschlagenes numerisches Gate.
- `additional_runtime_probe.gd` und `additional-contract.json`: tatsächlich eingesetzte diagnostische Teilprobe und Vertragsausschnitt.
- `core-phase-probe.json` und `core_phase_probe.gd`: ergänzende native Graphzeitmessung für Idle, March, Run und Talk.

Die vollständige diagnostische Teilprobe erfasst 20 Originalmodelle, 108 Core-Kommandos und 88 Owner-Clips mit 18.996 tatsächlichen Runtimeposen. Die 70.508 klassifizierten Familienproben enthalten Mehrfachzuordnungen derselben Beobachtungen zu Szenarien. Die 173 Gateeinträge sind entsprechend keine 173 unabhängig bewiesenen Ursachen. Es gibt keine Samplerfehler und keine Rohassetfehler; die exakte Quellenbindung ist bestätigt. **Das numerische Familiengate ist trotzdem fehlgeschlagen.** Exitcode 0 des Recorders bestätigt die abgeschlossene Aufzeichnung, keine Bewegungsfreigabe.

## 1. Was die Kontaktmessung tatsächlich misst

Die Produktionskette ist anhand von `character_core.gd`, `locomotion_graph.gd`, `foot_placement.gd` sowie den vier Core-Messadaptern geprüft:

1. Die Fixture deaktiviert den automatischen Physics-Tick des Actors und wartet jeweils auf `physics_frame`.
2. Sie ruft genau den vorhandenen `CharacterCore.advance_external_tick(1/60)` auf. Dieser lehnt den externen Aufruf bei zugleich aktivem automatischem Tick ab.
3. Der Core bewegt den echten CharacterBody, berechnet die tatsächliche Geschwindigkeit, schaltet seinen vorhandenen AnimationTree weiter und berechnet die vorhandene FootPlacement-Kette.
4. FootPlacement stößt die manuellen Skeleton-Modifikatoren an. Die Beobachtung wartet auf das native Signal `Skeleton3D.skeleton_updated` und liest die resultierende Pose.

Alle beobachteten Core-Fußgelenke stimmen in Weltkoordinaten mit `FootPlacement.solved_ankle` überein; maximaler Unterschied **0 m**. Das belegt den gemeinsamen finalen Pose-Zeitpunkt dieser beiden Beobachter. Es beweist nicht pauschal jeden denkbaren Schedulerfall, liefert aber keinen Anhaltspunkt für einen einfachen Ein-Frame-Versatz als Erklärung des gemeldeten Meterslips.

`motion_skin_measurement.gd` wertet Originalvertices, Skin-Gewichte, Bindtransformationen und aktive Morphs aus. Fußvertices werden anhand mindestens 0,5 Gewicht auf dem jeweiligen Fußknochen gewählt. In der hier verwendeten ebenen Fixture liegt die reale Bodenoberfläche bei Welt-y = 0. Sohlenpunkte innerhalb des vorhandenen 0,02-m-Bodenbands bilden die Kandidaten; der Core-Beobachter verlangt zusätzlich die Produktionsmerkmale `grounded` und `locked`.

Die Kandidaten besitzen stabile Schlüssel aus Oberfläche, Vertex und Fußseite. Der Beobachter erhält einen Weltanker nur, solange genau dieser Vertex in der nächsten Probe weiterhin im Bodenband liegt und die Produktionsverriegelung gültig bleibt. Verlässt er das Band oder wird entriegelt, entfällt der Anker. Diese Messdefinition erfasst somit **kontinuierlichen Kontakt nach dem vorhandenen Vertrag**, keine aus einer angenommenen Gangphase erfundene Stützdauer.

Der gepackte Skin-Sampler wird gegen seine skalare CPU-Auswertung kontrolliert; bei einer Abweichung über 20 µm fällt er auf diese zurück. Die Messung verändert weder Rig noch Kontaktwerte. Das ist keine Aussage über Kontaktkräfte; es ist eine geometrische Messung am nativen Ergebnis mit dem bestehenden Kontaktband.

### Ergebniszuordnung über Kommandogrenzen

`seed_previous()` übergibt Pose, Root und fortbestehende Kontaktanker an das nächste Kommando. Das ist für kontinuierliche Kontakte erforderlich. Ein interner FootPlacement-Ankerwechsel bei weiterhin `locked = true` und ohne tatsächliches Verlassen des Kontaktbands ist kein beobachteter neuer physischer Schritt. Den Messanker dabei zurückzusetzen würde die gemessene Bewegung verbergen.

Beim Gladiator erscheinen in Work, Block, Attack und Hit jeweils **0,514994919300079 m**. Der Wert bleibt einer fortgeführten Episode aus der vorausgehenden Bewegungs-/Bremsfolge zugeordnet; der genaue erste Kontaktframe dieser Episode wird im vorhandenen Maximalwertbericht nicht einzeln protokolliert. Er darf nicht als jeweils zusätzliche 0,515 m während jeder stationären Aktion dargestellt werden. Eine spätere zusätzliche Diagnose kann bereits bestehenden Episodenversatz und neu hinzugekommenen Versatz getrennt ausweisen; der bestehende Grenzwert und die kontinuierliche Episodenmessung bleiben dabei bestehen.

## 2. Exakte native Gladiatorbefunde

Gebundene Quelle: `prototype/assets/meshy/characters/unit_legacy_gladiator_0.glb`, 8.434.948 Byte.

SHA256: `85dc66b0f0162955d8d17e90f6c8722697e10bca1fa7495eaf27d5f09cb47123`.

| Core-Kommando | Maximaler Kontaktversatz, m | Übergang, m | Übergang, Grad | Frozen-Meldung |
|---|---:|---:|---:|---:|
| Idle | 0 | 0,000857 | 0,158259 | 0 |
| Talk | 0 | 0,003462 | 0,635506 | 0 |
| March | 0,864482462 | 0,002880 | 0,451108 | 0 |
| Run | 1,921508789 | 0,021660 | 2,672689 | 0 |
| Stop | 0,733717918 | 0,050914 | 5,782623 | 0 |
| Work | 0,514994919 | 0,012315 | 1,466604 | 0 |
| Block | 0,514994919 | 0,309573114 | 36,480245 | 1 |
| Attack | 0,514994919 | 0,309573114 | 36,480245 | 1 |
| Hit | 0,514994919 | 0 | 0,039565 | 1 |

Jedes dieser Kommandos enthält 121 native Posen über zwei Sekunden. Die größten Block-/Attack-Sprünge liegen am ersten Frame des neuen Kommandos: Position bei `Hand_L`, Rotation bei `Forearm_L`. Die physische Roottranslation und Rootrotation an diesen Grenzen betragen 0. Die maximale gemeldete Gelenkgeschwindigkeit von 18,574386835 m/s ist genau derselbe Positionssprung geteilt durch 1/60 s und keine zusätzliche unabhängige Laufbewegung.

## 3. Originalkurve, Geschwindigkeit und Fußverriegelung

Der unabhängige CPU-Beleg dekodiert die binäre GLB einschließlich ihrer tatsächlichen Accessoren, Byte-Strides, TRS-Hierarchie und Animationssampler. Die vorhandenen Modi `LINEAR` und `STEP` werden berücksichtigt; Rotationen verwenden SLERP. Pro Gang werden 601 normierte Phasen ausgewertet. Eine lineare Ausgleichsgerade im inneren Standphasenfenster bestimmt die rohe Längsgeschwindigkeit. Die Modellrotation des Adapters um π ändert das Vorzeichen der Längsrichtung, nicht deren hier verglichenen Betrag.

| Eigenschaft | March | Run |
|---|---:|---:|
| Originaldauer | 1,000000 s | 0,720000 s |
| Standphasengeschwindigkeit rechts | 1,301586690 m/s | 2,431917409 m/s |
| Standphasengeschwindigkeit links | 1,301713635 m/s | 2,431936549 m/s |
| Core-Zielgeschwindigkeit am Blendpunkt | 1,45 m/s | 3,8 m/s |
| Abspielrate dieses Blendpunkts | 1,0 | 1,0 |
| Maximale rohe Knöchelhebung rechts | 0,073481 m | 0,118208 m |
| Maximale rohe Knöchelhebung links | 0,075000 m | 0,118208 m |
| Anteil der Rohphase unter/gleich 0,055 m, rechts | 86,356 % | 68,885 % |
| Anteil der Rohphase unter/gleich 0,055 m, links | 86,522 % | 68,885 % |

Die vorhandene Autorenquelle `tools/characters/build_meshy_people.py` verwendet als Referenz Schrittweiten 1,30/1,75 m und Standphasenanteile 0,56/0,40. Die Rohkurven passen dazu numerisch. Diese Referenz ist keine neue Kontaktgrenze und ersetzt nicht den Herkunftsnachweis der zurückgewonnenen GLB. Auch die prozentualen Höhenanteile oben sind **Rohkurvenwerte**, keine bereits gemessenen nativen Kontaktzeiten nach AnimationTree und IK.

Der Graph verwendet die tatsächliche Geschwindigkeit zur Auswahl und Glättung des Blendpunkts. March und Run werden dabei jeweils mit Rate 1,0 erzeugt. Nur Sprint erhält bereits eine konstante Umzeitung gegenüber Run. Eine quellgebundene Kopplung zwischen tatsächlich zurückgelegtem Weg und Schrittphase fehlt an den normalen Geh-/Laufpunkten.

Rechnerisch entsprächen bei den genannten Autoren-Schrittweiten ungefähr 1,115-fache March-Rate und 1,563-fache Run-Rate den gewünschten Core-Geschwindigkeiten. Das sind diagnostische Vergleichswerte, **kein freigegebener Patch** und keine Empfehlung, die beabsichtigte Körpergeschwindigkeit abzusenken. Beschleunigung, Zwischenblends, tatsächliche Bewegung und die jeweiligen Modellfamilien müssen bei einer Reparatur mit berücksichtigt werden.

### Warum der Fußsolver die Differenz nicht zuverlässig verdeckt

`FootPlacement` berechnet die Fußhebung aus der rohen animierten Knöchelhöhe über der Referenzhöhe und verwendet `swing_threshold = 0.055`. Beim geraden Gehen stammt die Stützentscheidung ausschließlich aus dieser Höhe; die dort vorhandene explizite Phase wird nur für Drehschritte verwendet. Die Rohkurvenanalyse zeigt, dass dadurch sehr große Teile beider Gänge als gepflanzt gelten können.

Bei einem gepflanzten Fuß aktualisiert der Solver den Anker unter anderem, wenn der Abstand des neuen Bodenprobes vom alten Anker größer als `maximum_plant_drift = 0.24` wird. Dabei kann `locked` weiterhin wahr bleiben. Besteht das reale Sohlenkontaktband durchgehend fort, muss die Messung diese Verschiebung weiterhin zählen. Zusätzlich glättet der Solver das Ziel und begrenzt es anhand der echten Beinreichweite; die Hüftkorrektur ist ebenfalls begrenzt.

Der Quellbefund erklärt einen konkreten Weg zu wiederholtem Rutschen ohne neue Schritte. Die bisher gespeicherten Maximalwerte enthalten jedoch nicht die gesamte per-Frame-Folge von rohem Knöchel, Verriegelungswechsel und Reichweitenklemme. Deshalb lässt sich der Anteil jeder dieser Ursachen am Gesamtwert von 1,921509 m noch nicht quantitativ aufteilen.

## 4. UpperBody: Endpose exakt getroffen, Überblendung fehlt

Der native Graph hält einen einzigen veränderbaren `UpperClip`. `set_upper_body_clip()` setzt Animation, Timeline-Länge, Loopmodus und Zielgewicht. Es erfolgt kein expliziter Reset oder Seek der laufenden Zeit. `clear_upper_body()` setzt lediglich das Zielgewicht auf null.

Die Produktionsfixture ruft beim Kommandowechsel Clear und Set im selben Tick auf. Liegt das tatsächliche `UpperBody/blend_amount` bereits nahe 1, bleibt das Ziel nach Set wieder 1. Die vorhandene Glättung zwischen Base und Upper kann damit **keine Überblendung vom bisherigen Upper-Clip zum neuen Upper-Clip** erzeugen. Die vorherige Upper-Pose besitzt keinen eigenen ausblendenden Eingang.

Die Originalquelle und das native Ergebnis stimmen an den problematischen Übergängen wie folgt überein:

| Übergang der Original-Endposen | CPU-Position | Native Position | CPU-Rotation | Native Rotation |
|---|---:|---:|---:|---:|
| Work-Ende → Block-Ende | 0,309573175398 m | 0,309573113918 m | 36,4802338846° | 36,4802452627° |
| Block-Ende → Attack-Ende | 0,309573175398 m | 0,309573113918 m | 36,4802338846° | 36,4802452627° |
| Attack-Ende → Hit-Ende | 0 m | 0 m | 0° | 0,0395646812° |

Bei den ersten beiden Übergängen sind in beiden Auswertungen dieselben Knochen betroffen: `Hand_L` beziehungsweise `Forearm_L`. Die Positionsdifferenz zwischen CPU und Engine beträgt nur ungefähr 0,0000000615 m. Die kleine native Restrotation beim letzten Übergang betrifft den Kopf und ändert den Positionsbefund nicht.

Dies ist ein sehr starker Beleg, dass die neuen Aktionen an ihren Endposen erscheinen. Dazu passen die 36 Frozen-Meldungen über zwölf Core-Rigs: je Block, Attack und Hit. Die Rohclips selbst sind beweglich und bestehen ihre Raw-Frozen-Prüfung; beispielsweise erreicht der ursprüngliche Attack-Clip in der vorhandenen Rohmessung 4,232594 m/s maximale Gelenkgeschwindigkeit. Das Problem entsteht folglich nicht allein durch ein statisches Originalasset.

**Grenze der Aussage:** Die vorhandene separate Graphzeitprobe zeigt für Talk das Vorrücken von ungefähr 0,016667 s bis zum Klemmen bei 1,360000 s. Sie enthält nicht Work → Block. Die Übernahme beziehungsweise Klemmung der Upper-Zeit genau an dieser Grenze ist deshalb noch eine stark gestützte kausale Folgerung, keine direkt gespeicherte Zeitspur. Die nächste gezielte Beobachtung soll `UpperClip/current_position`, Länge, Loopmodus und Gewicht vor und nach genau diesem Wechsel festhalten.

Ein Timerreset allein stellt die bisherige Upper-Pose nicht wieder her und schafft keine Überblendung. Der anschließende Reparaturvorschlag muss deshalb sowohl die Clip-Lebensdauer als auch den echten Übergang zwischen Upper-Aktionen behandeln, innerhalb der vorhandenen CharacterCore-Autorität.

## 5. Nächste technische Schritte

| Priorität | Eng begrenzter Schritt | Erforderlicher Nachweis |
|---|---|---|
| 1 | Upper-Zeitachse und Upper-zu-Upper-Übergang im bestehenden Graph separat reparieren. | Work → Block → Attack → Hit: tatsächliche neue Clipzeit, bewegte Aktionen, erhaltene Spine-Maske, unveränderte Sprung- und Kontaktgrenzen. |
| 2 | Eine einzige begrenzte native Kontaktspur am selben Gladiatorlauf erfassen. | Tatsächliche Körpergeschwindigkeit, aktive Clipzeit/Blendgewichte, roher Knöchel, Fußkontaktband, `locked`, alter/neuer Lockpunkt, Ziel vor/nach Reichweitenklemme und finales Sohlenvertex. |
| 3 | Gangphase an quellgebundene Schrittweite und tatsächliche Bewegung koppeln; Stütz-/Schwungwechsel und Ankerfreigabe kohärent halten. | Native Gehen-/Laufen-/Stoppen-Probe auf realem Boden und anschließend die unveränderten Familien-, LOD-, Deformations- und Ausrüstungsgates. |
| 4 | Fehlerberichte um Episodenherkunft ergänzen, sofern nötig. | Bestehenden kontinuierlichen Kontaktversatz beibehalten; zusätzlich bereits vorhandenen und neu entstandenen Versatz klar zuordnen. |

Keine neuen Controller oder Assets sind dafür durch diesen Befund erforderlich. Kein Kollisionsradius, Gangtempo oder Qualitätsgrenzwert soll zur rechnerischen Freigabe reduziert werden. Die bestehende Driftbegrenzung darf nicht durch ein Zurücksetzen der Messanker unsichtbar gemacht werden.

Die native Owner-Penetration von maximal 0,013750 m und weitere Loop-/LOD-Werte gehören nicht automatisch zur hier isolierten Gladiatorursache; sie bleiben eigenständige offene Familienbefunde. Ebenso ersetzt die bestandene ältere CharacterCore-Bindungsprobe mit 1.821 Prüfungen keinen Kontakt- oder Übergangsnachweis.

## 6. Reproduzierbarkeit und gesicherte Diagnoseartefakte

Alle neuen Dateien liegen ausschließlich hier:

`/home/agent/imperathen_checks_20261130/motion/core-root-cause-audit/`

- `read_glb_motion.py`: tatsächlich ausgeführter, unveränderliche Quellen lesender CPU-Sampler.
- `raw-glb-calibration.json`: berechnete Kurvenwerte, Endposendifferenzen, exakte GLB-SHA sowie Quellhashes vor/nach der CPU-Auswertung.
- `audit-evidence.json`: SHA256 und Pfade sämtlicher Eingangsbelege, Vergleich aller 13 nativen Quellenbindungen, alle neun Gladiator-Kommandowerte, vollständige 17-Knoten-Hierarchie der Originaldatei, Skin-Jointliste und alle elf Animationen mit ihren tatsächlichen Kanälen/Samplern, Zeiten, Interpolationsmodi und Hashes der dekodierten Accessorwerte. Python-/NumPy-Version sind ebenfalls festgehalten.
- `CHARACTER_CORE_CONTACT_CAUSES_20261130.md`: dieser Ursachenbericht.

Reproduktion der CPU-Auswertung:

```bash
python3 /home/agent/imperathen_checks_20261130/motion/core-root-cause-audit/read_glb_motion.py \
  --root /home/agent/imperathen_nullstand_20261130 \
  --output /home/agent/imperathen_checks_20261130/motion/core-root-cause-audit/raw-glb-calibration.json
```

Diese Auswertung simuliert weder AnimationTree noch Godot-Importresampling oder native IK. Sie erklärt die Originalkurve und den Endposenvergleich. Die bestehenden nativen Aufzeichnungen bleiben die maßgeblichen Belege für das tatsächlich ausgeführte Verhalten. Während dieses Audits wurde kein Godot-Prozess gestartet und keine aktive Projektquelle, Importdatei, UID, Qualitätsgrenze oder CI-Konfiguration geändert.

## Versionierte Ablage

Die hier bezeichneten historischen Arbeitsverzeichnisse bleiben für die
Reproduzierbarkeit im Bericht erhalten. Auswerter, Hashindex, CPU-Ergebnisse
und vorhandene zusätzliche Phasenprobe sind dauerhaft unter
`evidence/gitlab_recovery_20261130/core_root_cause/` abgelegt. Die ursprüngliche
native Gesamtdiagnose liegt verlustfrei komprimiert im benachbarten
Verzeichnis `motion_adapters/`. Kein neuer Laufzeitfix wurde durch diesen
lesenden Ursachenbericht eingespielt.
