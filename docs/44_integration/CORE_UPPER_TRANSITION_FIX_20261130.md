# Native CharacterCore-Upper-Transitionskorrektur – 30.11.2026

## Ergebnis und Bezug

Der bisher nur archivierte Upper-Transition-Vorschlag ist in die tatsächlichen Laufzeitdateien übernommen und mit Godot 4.7.2 nativ geprüft. Die isolierte Korrektur basiert auf GitLab-Commit `6cb237a996b33658c3c6b275ad8e1ae68008d006`. Alle sechs zuvor entstandenen GitLab-Reparatur- und Dokumentationscommits bleiben damit Vorfahren dieses Fixes. Der historische Vorschlag unter `proposals/core_upper_transition_20261130/` bleibt unverändert; seine damalige Aussage „noch nicht ausgeführt“ beschreibt ausschließlich den früheren Stand.

Die neue Regression besteht auf zwölf originalen Militärmodellen (Gladiator, Mail Soldier und Segmentata mit jeweils LOD0–3): **141.398 Assertions, 8.508 finale native Skeleton-Posen, null Fehlassertionen**. Sie ist als `character_upper_transition` im zentralen `tools/check_prototype.py` registriert. Alle sieben unten aufgeführten gezielten Enginegruppen bestehen zusätzlich die vorhandene strenge Runnerprüfung: Exitcode 0, erforderlicher Erfolgsmarker und keine `SCRIPT ERROR`, `Parse Error`, `ERROR` oder `USER ERROR`.

**Diese gezielte Korrektur ist keine Gesamt-Motion-, GitHub-/GitLab-Pipeline-, Render-, Geräte- oder APK-Freigabe.** Fußkontakt, Gangphasenkalibrierung und die anderen bestehenden Releaseblocker müssen auf der gemeinsamen Integrationsrevision gesondert bestanden werden.

## Nachgewiesene Ursache und Änderung

Die ursprüngliche APK-Pipeline [3130493428](https://gitlab.com/Ullmann27/Imperathen/-/pipelines/3130493428), Job [18474714739](https://gitlab.com/Ullmann27/Imperathen/-/jobs/18474714739), scheiterte vor dem APK-Export. Die bereits quellengebundene [CharacterCore-Ursachenprüfung](Character-Core-Causes-20261130.md) belegt unter anderem den Work→Block-Sprung von 0,309573 m und 36,480245°. Der alte Graph tauschte die Animation eines bereits laufenden Upper-Knotens aus, ohne die Zielzeit neu zu starten und ohne zwischen zwei Upper-Posen zu überblenden. Der entsprechende Geschwindigkeitspeak war eine Poseänderung innerhalb eines 60-Hz-Ticks; eine Änderung der zulässigen Gehgeschwindigkeit würde diesen Fehler nicht reparieren.

`locomotion_graph.gd` verwendet innerhalb desselben vorhandenen AnimationTree nun zwei native Upper-Zustände. Eine 0,14-s-Überblendung erhält die ausgehende Pose und Uhr; der unbenutzte Zustand startet die neue Originalanimation bei null. Der vorhandene Spine-Filter, der äußere Layerblend, die öffentliche CharacterCore-Schnittstelle, CharacterBody-Kollisionen und die nativen Körper-/Fußmodifikatoren bleiben angeschlossen. Es gibt keinen zusätzlichen AnimationPlayer-Takt und keine neue Bewegungsautorität.

Wiederholte positive Aufrufe desselben Clips halten den laufenden Intent. Explizites `clear_upper_body()` mit anschließender Aktivierung desselben Clips startet eine neue Aktion. Während beide Zustände beitragen, wird kein beitragender Animationsknoten umgeschrieben; der letzte wartende Intent beginnt nach dem tatsächlichen Fade-Ende. Clear verwirft wartende Intents; ungültige Clips sowie NaN und Inf bleiben abgewiesen. Equipment-Marker und Trefferzeitpunkte werden nicht neu definiert.

Der bestehende Loop-Beobachter liest jetzt auch die tatsächlichen aktuellen und ausblendenden Upper-Zustände. Er behält seine Vier-Pose-/60-Hz-Sekantenmessung und die bisherige direkte Upper-Knotenform bei. Eigene Aktivierungskennungen trennen einen absichtlichen Neustart von einem Loop-Wrap. Das zusätzliche Feld `source_contributing` legt offen, ob ein ausgehender Stream bei einer gemessenen Pose noch beiträgt. Die Regression beobachtet die reale ausblendende Initial-Idle-Uhr und vollständige Base-Wraps. Die Original-Militärclips sind importseitig One-Shots; eine vollständige Upper-Loop-Wiederholung dieser Clips wird nicht behauptet.

## Native Nachweise

Engine: `4.7.2.stable.official.ed1daf0bf`. Jede neue Upper-Probe wartet auf `physics_frame`, ruft genau einmal `advance_external_tick(1/60)` auf und liest die Pose erst im tatsächlichen `Skeleton3D.skeleton_updated`-Signal. Der automatische Actor-Tick ist ausgeschaltet; ein zweiter Tick wird nicht simuliert. Der Test wartet auf das wirkliche Clipende, prüft Work→Block→Attack→Hit, explizite Hit-Wiederholung, fortlaufende Attack-Halteaufrufe, schnelle Folgeintents, Abbruch, Rückkehr zum aktiven Intent und fehlerhafte Eingaben.

Ein beim ersten Lauf entdeckter Fehler der vorgeschlagenen Testbereinigung wurde tatsächlich behoben: Ein Actor darf nicht synchron aus dem gerade laufenden Skeleton-Signal heraus freigegeben werden. Der endgültige Test verwendet `queue_free()` und wartet auf den nächsten Prozessframe. Der erste Lauf mit Engine-ERROR zählt nicht als bestandener Nachweis. Ein anfänglich unvollständiger Equipment-Fixture-Import wurde mit den echten Repository-PNGs und JSON-Katalogen vervollständigt; es wurden keine Ersatzmodelle oder Katalogattrappen eingesetzt.

| Gezielte Prüfung | Ergebnis | Laufzeit (s) |
|---|---|---:|
| `character_phase1` | `CHARACTER_PHASE1_RESULT checks=178 failures=0`; strenger Runner bestanden | 0.890 |
| `character_phase2` | `CHARACTER_PHASE2_RESULT checks=117 failures=0`; strenger Runner bestanden | 1.550 |
| `meshy_core` | `MESHY_CORE_RESULT checks=1821 failures=0`; strenger Runner bestanden | 4.333 |
| `character_upper_transition` | `CORE_UPPER_RESULT checks=141398 failures=0 sources=12 frames=8508`; strenger Runner bestanden | 6.673 |
| `character_phase2_unit_legacy_gladiator` | `CHARACTER_PHASE2_RESULT checks=117 failures=0`; strenger Runner bestanden | 1.726 |
| `character_phase2_unit_legacy_mail_soldier` | `CHARACTER_PHASE2_RESULT checks=117 failures=0`; strenger Runner bestanden | 1.732 |
| `character_phase2_unit_legacy_roman_legionary_segmentata` | `CHARACTER_PHASE2_RESULT checks=117 failures=0`; strenger Runner bestanden | 1.742 |

Die Phase-2-Erweiterungen verwenden zusätzlich die originalen Gladiator-, Mail-Soldier- und Segmentata-LOD1-Modelle mit tatsächlich geladenem Gladius/Scutum und den bestehenden Besitz-, Socket-, Marker-, Abbruch- und Lifecycle-Prüfungen. Die `meshy_core`-Gruppe prüft alle zwanzig originalen Familien-/LOD-Kombinationen des vorhandenen Adapters.

### Unveränderte Grenzwerte

Die folgenden Maxima beziehen sich auf die fünf explizit geprüften belegten Layerwechsel bzw. Wiederholungen in allen zwölf Militärmodellen. Loop-Werte entstammen den tatsächlichen nativen Beobachtungen im gesamten Test. Alle Werte sind Maxima, keine Mittelwerte.

| Messgröße | Höchster gemessener Wert | Bestehende Grenze |
|---|---:|---:|
| Erste finale Pose nach Clipwechsel: Position | 0.000000000 m | 0,06 m |
| Erste finale Pose nach Clipwechsel: Rotation | 0.055952910° | 20° |
| Tatsächliche Folgepose: lineare Geschwindigkeit | 6.355458051 m/s | 12 m/s |
| Tatsächliche Folgepose: Winkelgeschwindigkeit | 792.207755413°/s | 2400°/s |
| Native Loop-Naht: Position | 0.007397693 m | 0,03 m |
| Native Loop-Naht: Rotation | 1.196812534° | 12° |

Der Positionswert 0 m am ersten Fade-Sample folgt der nativen Überblendung ab Gewicht null. Die nachfolgenden Posen und Zieluhren laufen nachweislich weiter; der Test fordert für jeden relevanten Upper-Clip dieselbe Mindestbewegung von 0,003 m oder 1° und prüft das Erreichen des originalen Clipendes. Ein eingefrorener Layer kann diese Prüfung nicht allein mit einem ruhigen Übergang bestehen. Die Releasegrenzen in `tools/motion_quality_gate.py` und der Motion-Vertrag wurden nicht geändert.

### Umfang der lokalen Umgebung

Die Läufe verwenden eine unabhängige, frisch von Godot importierte Dependency-Fixture mit 281 echten Produktionsdateien. GDScript-, Szenen-, Daten- und Assetbytes werden aus dem geprüften Quellstand beziehungsweise den bereits hashverifizierten Originalpaketen übernommen. Die getrackten Importparameter der regulären Frontier- und Ausrüstungsressourcen sind erhalten. Die externen recovered Modelle besitzen keine getrackten Import-Sidecars und werden wie im vorhandenen CI-Staging frisch importiert. Ein eigener Godot-Cache und temporäre XDG-Datenverzeichnisse verhindern Eingriffe in andere Checkouts oder Spielstände. Der volle Dorf-/Release-Checkout wurde hier nicht ausgeführt.

Die tatsächlich ausgeführte Hilfsdatei `run_core_fixture_checks.py` verwendet die unveränderte strenge Funktion `run_check` des zentralen Runners gegen diese isolierte Projektwurzel. Die vollständigen Rohlogs, der Quellenmanifest und die Hilfsdateien liegen im Nachweispaket. Ein vollständiger zentraler Runnerlauf auf der späteren gemeinsamen Integrationsrevision bleibt eine eigene erforderliche Abnahme.

Für die gemeinsame Revision ist der zusätzliche Test reproduzierbar registriert:

```sh
python tools/check_prototype.py --godot godot --keep-going --only character_phase1 character_phase2 meshy_core character_upper_transition --report /tmp/imperathen-core-regression
```

Der explizite native Upper-Aufruf lautet:

```sh
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --fixed-fps 60 --script res://tests/core_upper_transition_test.gd -- --all-lods --receipt=/tmp/core-upper-transition.json
```

## Quellen- und Nachweisbindung

| Geprüfte Datei | SHA256 |
|---|---|
| `prototype/scripts/character_core/locomotion_graph.gd` | `461f4e6d78b529ae450cbcbc230ac5183657d122bfc35da817a5959d6287efe8` |
| `prototype/tests/motion_core_loops.gd` | `0dc5359c9bac51d7f3723870d4aff5959314b09b614adb08a86ad81f27f84673` |
| `prototype/tests/core_upper_transition_test.gd` | `00c3864a37f0e4e993a520c04addef8e3e327292f7723dc38cbce2e3779a4dad` |
| `tools/check_prototype.py` | `679a87a9c311cc63ea643cf525dc71c9fa2345254f3a347f3f9ea82ba556ca71` |

| Tatsächlich importierte Modellquelle | SHA256 |
|---|---|
| `res://assets/meshy/characters/unit_legacy_gladiator_0.glb` | `85dc66b0f0162955d8d17e90f6c8722697e10bca1fa7495eaf27d5f09cb47123` |
| `res://assets/meshy/characters/unit_legacy_gladiator_1.glb` | `f2ade0ca0ef8732022fe38165dd4392c769ceab6101d2afcc1726f1dcdac5d8b` |
| `res://assets/meshy/characters/unit_legacy_gladiator_2.glb` | `92686b8cc50f0d98f53052ef72363dfb23ab9f7bcb8b95861ce366d9b6a712ae` |
| `res://assets/meshy/characters/unit_legacy_gladiator_3.glb` | `94b080281e00e07fa2ed0c0a695aaed3c49e4f78d4e9532540e1c5e6d5f650fb` |
| `res://assets/meshy/characters/unit_legacy_mail_soldier_0.glb` | `08c2a0c4da2d5e07442290f29a2153057cf45edc61fc462faf63085ac8ad8543` |
| `res://assets/meshy/characters/unit_legacy_mail_soldier_1.glb` | `4ba5fc09681e12a3ec891e34288fa3c082c3b786f8943f4200d3696d3dab0a82` |
| `res://assets/meshy/characters/unit_legacy_mail_soldier_2.glb` | `0dc844d049cc272a54a41ad2be4cf24c6d70d490cb131c3dfc7045e92d37ab18` |
| `res://assets/meshy/characters/unit_legacy_mail_soldier_3.glb` | `c66720ad8f4abceca95a9dcc59d451f28570b2f7013410281ea3d7d7ba135d51` |
| `res://assets/meshy/characters/unit_legacy_roman_legionary_segmentata_0.glb` | `5abe84a09fe50b63c599b6236ccb0304800700e0b7c6baf1b10614424f363510` |
| `res://assets/meshy/characters/unit_legacy_roman_legionary_segmentata_1.glb` | `850476a5f83bcade108ef6400dc94201325846257ce3ebf61d12180b5c75685f` |
| `res://assets/meshy/characters/unit_legacy_roman_legionary_segmentata_2.glb` | `1c786533f698d8ff2f8767dc1b478b88d341a8e2686c0010f691e9e56f6d7cba` |
| `res://assets/meshy/characters/unit_legacy_roman_legionary_segmentata_3.glb` | `c0e57b979402cde4f066399981050210dd132577d5d6226bd0a5b92e07d35298` |

Vollständiges natives Receipt: `37206646` Byte, SHA256 `4d0ee12147dfb9c31ef414f9f353cedb105d59edb07b62638e3783dddec3d91f`. Reproduzierbar gzip-komprimiert: `3868431` Byte, SHA256 `fb1935aa784e1ba04826910998783729b4fab0c31af22aedb6f38a03258682f7`. Es enthält sämtliche 8.508 finalen Knochenposen, native Clip-/Fadezeiten, Quellhashes, Fallresultate und Loopbeobachtungen.

Lokales Übergabepaket: `/workspace/scratch/474b79265092/audit/gitlab/core-upper-transition-20261130/`. Der registrierte zentrale Test schreibt sein vollständiges Receipt bei jedem Lauf neu in das jeweilige Reportverzeichnis (`core-upper-transition.json`). Das lokale Receipt wird weder als GitLab-Artefakt noch als Ergebnis einer noch nicht ausgeführten gemeinsamen CI ausgegeben.

## Drei getrennte Prüfschritte

- **Godot Architect, simulierte Codeprüfung:** native Zweizustandsüberblendung im vorhandenen Graph; unveränderte öffentliche Methoden und Spine-Maske; kein zweiter Core, kein direkter Animationsuhr-Treiber. Die verwendeten Playback- und Transition-Methoden sind native Godot-4.7-APIs.
- **Bug-Hunter/QA, simulierte Codeprüfung und getrennte reale Tests:** Null-/Finite-Guards, Intent-Koaleszierung, Explicit-Replay und Signal-Lifecycle geprüft. Die sieben oben ausgewiesenen Godot-Prozesse sind tatsächliche neue Ausführungen. Wiederholte bereits vorhandene BlendSpace-Namenswarnungen gelten nicht als neuer Fehler; keine Engine-ERROR wurde akzeptiert.
- **Lead Integrator, Integrationsprüfung:** zentraler Test registriert; Python-Syntaxprüfung erfolgreich; Architekturindex für 280 Runtime-Skripte regeneriert und unverändert aktuell; Generatorregression 14/0; `git diff --check` erfolgreich. Ausstehend sind die Übernahme über einen nachvollziehbaren GitHub-PR und die vollständigen unabhängigen Prüfungen beider Plattformen auf der gemeinsamen Quellrevision.

## Verbleibende tatsächliche Aufgaben

Kontinuierlicher Fußkontakt und Sohlenpenetration, Authored-Gangtempo, weitere Owner-/VillagePerson-Adapter, alle übrigen Motionfamilien, quellgebundene visuelle Abnahmen und reale Android-Gerätetests bleiben eigenständige Releaseanforderungen. Diese Änderung verändert weder den 15-mm-Slip-Grenzwert noch Messanker oder Marker, um ein grünes Ergebnis zu erzeugen. Eine signierte APK oder Gesamtfreigabe lässt sich aus diesem Teiltest nicht ableiten.
