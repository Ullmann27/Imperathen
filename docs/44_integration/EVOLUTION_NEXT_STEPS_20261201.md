# AETERNA Evolution: nächste Integrationspunkte, 1. Dezember 2026

## Ergebnis und Geltungsbereich

**Die abschließende gemeinsame Prüfung besteht mit 42/42 Pflichtgruppen,
Exit 0 und unveränderten Quell-/Ressourcenbytes.** Die Änderungen und die
Originalbelege sind in [Entwurfs-PR #235](https://github.com/Ullmann27/Imperathen/pull/235)
für den bisherigen gemeinsamen Entwicklungszweig zusammengeführt.

Die gemeinsame Quelle aus `92cf09078d54e28a2310851b0d3dbf7a48272c1d` und
`6caff0efb36acf741a4f2dcc336eb98e4b466f51` ist zusammengeführt. Diese Runde
schließt konkrete Fehler beim Wasserholen, beim Eintritt in den Jugendkampf,
bei der Dialogkamera, der Prologzeit und der Belegübergabe. Die ursprünglichen
Figuren und Weltressourcen wurden mit den vorhandenen Produktionswerkzeugen
wiederhergestellt und tatsächlich in Godot 4.7.2 importiert.

**Eine neue APK, eine grafische Sichtabnahme und eine Prüfung auf dem Fold7
liegen noch nicht vor.** Der Gesamtauftrag bleibt in dem
[28-Abschnitte-Register](EVOLUTION_REQUIREMENTS_COVERAGE_SUPPORT_20261130.md)
mit seinen weiterhin offenen Anforderungen dokumentiert.

## 1. Wasserholen wird erst nach Abschluss verbucht

Die vorherige Hauptszene führte den bestehenden Missionsbefehl bereits vor
der körperlichen Brunnenhandlung aus. Der native Gegenlauf reproduziert bei
`action_clock = 0.0` und laufender Animation einen gefüllten Krug, die nächste
Aufgabe und das Ereignis `I-01.water.well`. Auch nach Abbruch und Continue
blieb dieser vorzeitige Erfolg bestehen.

Main hält jetzt nur die laufende Absicht vor. Der Props-Knoten meldet Abschluss
oder Abbruch, nachdem er seine Präsentation bereinigt hat. Erst ein erfolgreicher
Abschluss löst den bisherigen WorldModel-Befehl aus. Wiederholte Meldungen,
Abbruch im letzten Animationssample und ein Weltwechsel können keine zusätzliche
Buchung auslösen. Das bestehende Missions- und Speichermodell bleibt zuständig.

Der unveränderte Fehlerstand scheitert mit 9 sachlichen Fehlern; der korrigierte
vollständige I-01-Funktionstest besteht mit 277 Prüfungen. Die Vorher-/Fixbytes,
identischen übrigen Eingänge und die Wiederherstellung sind im
[Wasser-/Kameranachweis](evidence/i01_camera_water_20261201/README.md) erhalten.

Der zusammenhängende Durchlauf erreicht über Wasser, Frühstück, Finale,
Speichern, wieder aufgebaute Hauptszene, Continue und Aurelia tatsächlich
`opening / i03_vid_a / i03_a_coins` bei Marcus. Gemessen wurden 101,0 Meter
reguläre Bewegung und für die Brunnenhandlung dieses Durchlaufs 1.623 Takte
bei 60 Hz, also 27,05 Sekunden. Es entsteht genau ein Brunnenereignis.

## 2. Originaljugendliche verwenden ihre tatsächliche Kampfgeometrie

Zivile und gerüstete Originalfiguren verwenden nun durchgehend ihre eigenen
Profile in MeleeTracks, MeleePose und MeleePresenter. Beide Originalfamilien
haben 35 Knochen und vier LODs. Acht vorhandene Techniken verwenden aufgezeichnete
Clips; vier verwenden weiterhin ihre vorhandene prozedurale Darstellung.
Diese Runde behauptet keine zwölf neu aufgezeichneten Animationen.

Vor einem Angriff bremst der bestehende CharacterBody ab. Die vorhandene
Figurenpräsentation blendet dann 0,12 Sekunden in den gemessenen ersten
Kampfframe. Erst danach beginnt der bisherige Domainangriff mit Zeit null.
Vorbereitung bucht keine Ausdauer, Treffer oder Schäden. Die aktive
Trefferphase enthält keinen zusätzlichen Übergangsblend. Modellkosten,
Technikdauern und die einzige Bewegungsautorität bleiben erhalten.

Für beide Originalfamilien wurden 24 Technikprofile erneut aus den tatsächlichen
Posen gemessen; der Gesamtvergleich aller 45 Technik-/Rigkombinationen und
18 Abwehrprofile besteht. 72 Eintrittsfälle decken zwei Originalfamilien,
zwölf Techniken und Stillstand/Gehen/Laufen ab. Die maximale Abweichung zur
gespeicherten Kontaktgeometrie beträgt dabei 0,08566 mm bei unveränderter
2-mm-Grenze. Das ist eine Geometriemessung, keine Beurteilung der natürlichen
Wirkung der Bewegung.

Weitere Absicherungen beenden vorgemerkte Angriffe beim Laden, bei einem
angenommenen Ortswechsel und beim Aufsteigen. Der Reitpfad bewahrt dabei die
echte Sitzpose. Zusätzlich ist der ungültige Zugriff auf das Jugendoutfit
beim Wechsel zu einem Erwachsenenmodell behoben.

Die Profilprüfung besteht mit 424, die Eintritts-/Abbruchprüfung mit 720,
der Presenter-Vergleich mit 984 und die originale Stütz-/Hautprüfung mit
338 Prüfungen. Der [Abbruchnachweis](YOUTH_COMBAT_PENDING_20261201.md) enthält
die tatsächlichen Teleport-, Auf-/Absteig- und Domänenkontrollen.

## 3. Kamera, Prolog und Wetter

Die gewöhnliche Marcus-Unterhaltung verwendet die vorhandene Dialogkamera
mit tatsächlichem Augen- und Spineanker. Die rekonstruierte adaptive
Komposition berücksichtigt den unteren Dialogbereich sowie die durch
Hindernisse verkürzte Kameradistanz. Der ursprüngliche Test bleibt unverändert
und besteht mit 140 Prüfungen. Kollisions- und Schulterkameraprüfungen bestehen
ebenfalls. Die geometrischen Referenzpunkte ersetzen keine Bildkontrolle der
vollständigen Hautsilhouette.

Der Prolog verwendet weiterhin seine 54 tatsächlichen Originalrigs. Die
ausdrückliche Filmuhr steuert jetzt Figuren, Kommandanten und Stoffwind, ohne
zweiten autonomen Bühnentakt. Pause und unsichtbare Eltern frieren diese
Darstellung ein. Historisches Sturmlicht und Environment werden beim Übergang
in die Familiensequenz zurückgegeben. Die Bühnenprüfung besteht mit 439,
die Wetterprüfung mit 63 und der bestehende Opening-Director mit 455 Prüfungen.

## 4. Die vollständigen Produktionsressourcen sind wiederhergestellt

Die gepinnten Originaljugend- und ACCAD-Archive wurden geprüft; zivile und
gerüstete Derivate sowie Marcus entstanden mit den vorhandenen Werkzeugen.
Die 19 ursprünglichen Modellfamilien wurden aus den vorgesehenen Archiven
wiederhergestellt. Taberna stammt aus dem vorhandenen verifizierten CI-Archiv;
Fabrica R4 und ihre neun Einzelobjekte stammen aus den versionierten R4-Payloads.
Werkstattbake, Verifikation, erneuter Import und das Laufwegeraster endeten
jeweils mit Exit 0 ohne Script-, Parse- oder ERROR-Zeilen.

Der vorhandene Vegetationsbaker erzeugte aus 15 Original-GLBs die fehlenden
30 Albedo-/Normalatlanten. Quellgeometrie und Rasterbelegung wurden dabei
durch den bestehenden Generator geprüft. Auch der anschließende normale
Godotimport bestand. Editorcache oder UID-Dateien wurden nicht als Ersatz für
einen tatsächlichen Import übernommen.

Der erste vollständige Prüflauf fand außerdem veraltete Stadtdateien: Die
sichtbare GLB enthielt 63 Marktstände, 120 Straßendetails und 86 benannte Bäume;
die geladenen Kollisionsdaten enthielten für diese Gruppen jeweils null
Körper. Der vorhandene Generator enthielt die notwendigen Körper und die
0,16-m-Bordsteinkronen bereits.

Der kanonische Stadtbau wurde deshalb vollständig nachgeholt. Alle zehn
Layouttests und der Abgleich von 648 sichtbaren Objekten mit 647
Kollisionskörpern bestehen. Die unveränderte native Stadtprüfung besteht
danach mit 309 Prüfungen über vier Qualitätsprofile. Der separate
Werkstatttest besteht mit 2.477 Prüfungen und 78,83 Metern tatsächlichem
Laufweg. Originale rote und grüne Ergebnisse stehen im
[Stadtbelegpaket](evidence/evolution_recovery_20261201/city-original-rebuild/retained-files.json)
und in den [nativen Folgeprüfungen](evidence/evolution_recovery_20261201/city-original-rebuild/native/qa_city_routes.json).

Die erzeugten Modelle bleiben Produktionsinputs. Der kanonische Build erzeugt
sie erneut aus den dokumentierten Quellen; sie werden nicht als private
Original-GLBs in diesen Implementierungscommit aufgenommen.

## 5. Pflichtprüfungen und echte Aufnahmebelege vor einer APK

Der vorhandene Snapshotweg verlangt jetzt 42 native Prüfgruppen. Die neuen
JSON-Ergebnisse müssen genau einmal vorkommen, positive echte Prüfzahlen
und eine leere Fehlerliste besitzen und mit ihrer gespeicherten Messdatei
übereinstimmen. Veraltete, fehlende oder widersprüchliche Ergebnisse sperren
den Export.

Eine zusätzliche Pflichtstufe erfasst den wirklichen I-01-Durchlauf bis
Marcus einschließlich Wasserframes, die drei Originalbewegungsfamilien und
den Prolog. Sie verlangt einen vorhandenen grafischen Displayzugang,
fortlaufende echte Bildfolgen, vollständige Bewegungssegmente, decodierbare
Videos sowie unveränderte Quellen und Eingangsmodelle. Quellen, Logs, Frames,
Quittungen und MP4-Dateien bleiben über Prüfsummen gebunden. Der Status heißt
`captured_unreviewed`; eine Sichtabnahme wird damit nicht erteilt.

Das Capturemanifest ist mit Kandidatenstatus und APK-Buildreport verbunden.
Der Diagnosesammler übernimmt die gebundenen MP4- und JPEG-Dateien jetzt
vollständig. Fehlen sie, wird die Kandidatenveröffentlichung gesperrt.
Fehlerlogs bleiben dennoch rettbar. Der
[Übertragungsnachweis](CAPTURE_TRANSFER_20261201.md) erklärt die ausgeführten
41 Kopier-/Manipulationsprüfungen und den noch offenen externen Readback.

Die Capture-/Workflow-/Snapshot-/Kandidaten-/Android-Build-Suiten bestehen
zusammen mit 79 relevanten Python-Tests. Der Architekturindex wurde aus den
280 Runtime-Skripten neu erzeugt und mit seinen 14 bestehenden Regressionen
geprüft. Diese Nachweise enthalten keinen grafischen Lauf.

### Erster gemeinsamer Durchlauf und erhaltene Befunde

Der erste serielle Lauf aller 42 Gruppen bestand zu 40/42; der Quellfingerprint
blieb unverändert. Die zwei roten Gruppen waren der bestehende Action-World-Test
und die Stadtwege. Das vollständige
[Erstergebnis](evidence/evolution_recovery_20261201/first-42/summary.json) bleibt
erhalten.

Der Action-World-Test prüfte den Angriff unmittelbar nach dem UI-Signal und
sendete Folgebefehle in festen Abständen ohne die neue Vorbereitungsphase.
Alle zwölf nachfolgenden Einzelkontaktprüfungen bestanden schon in diesem
roten Lauf. Die stärkere Prüfung beobachtet den begrenzten tatsächlichen Weg
von Vorbereitung über genau einen angenommenen Befehl und Kontakt bis Idle.
Die 14 Übungstreffer, zwölf Techniken, Wände, Pause und Save/Continue bleiben
verbindlich. Die Kontaktgrenze verwendet das tatsächliche Originalprofil und
seinen Maßstab.

Der gezielte neue Action-World-Lauf besteht mit 538 Prüfungen. 29 Angriffe
werden jeweils nach acht Vorbereitungstakten genau einmal zugelassen; der
erste Kontakt erfolgt im elften Domain-Takt. Nach dem wirklichen Neustart
bleiben 27 Übungstreffer gespeichert. Alle Kampflaufzeitbytes sind gegenüber
dem roten Lauf unverändert. Die vier geänderten Eingänge sind dieser stärkere
Test und die drei kanonisch erneuerten Stadtdateien. Der
[Phasennachweis](ACTION_WORLD_PHASE_20261201.md) enthält die vollständigen
Originalprotokolle und 118 Phasenereignisse.

### Abschließende gemeinsame Prüfung

Nach den gezielten Reparaturen wurde die gesamte vorgeschriebene 42er-Kohorte
erneut seriell mit vollständigen Originalressourcen ausgeführt. **42 Gruppen
bestanden, keine Gruppe scheiterte, der Prozess endete mit Exit 0.** Die
Prüfgruppen benötigten zusammen 367,04 Sekunden. Das ist eine Laufzeit dieser
Headless-Prüfung, keine Geräte- oder Bildratenmessung.

| Bindung | Tatsächlicher Wert |
|---|---|
| Lokaler Prüfcommit | `0bdfc1fd04dcec40a96cd0e0f12b425a44c64ac8` |
| Veröffentlichter Commit mit identischem Tree | `e0d983af42fd11feb3e231ce5e9f274b1fb688d7` |
| Identischer Git-Tree | `79790f8e2260f7fb9b82138ffa36b63c7ba85d31` |
| Tatsächlicher Runtime-/Inputfingerprint | `bb47f1a611801faba88b454b099df78d84cd530bff2fdda0aa4bf7cbc63c5770` |
| Engine | `4.7.2.stable.official.ed1daf0bf` |
| Quellen während aller Prüfungen unverändert | `true` |

Die unterschiedlichen Commit-IDs entstehen durch die Metadaten des
authentifizierten Veröffentlichungswegs. Die vollständigen Git-Trees wurden
auf Gleichheit geprüft; es wird keine identische Commit-ID behauptet.
Der spätere Belegcommit ergänzt Dokumentation und Originalprotokolle. Die
[finale Ergebnisquittung](evidence/evolution_recovery_20261201/final-42/summary.json),
[verlustfreien Originaldateien](evidence/evolution_recovery_20261201/final-42/retained-files.json)
und die [Quellzuordnung](evidence/evolution_recovery_20261201/final-tested-source-identity.json)
belegen den tatsächlichen Lauf. Die unabhängige vollständige Motion-Qualitäts-
und Sichtabnahme wird darin weiterhin ausdrücklich nicht beansprucht.

## 6. Noch offene Bau- und Abnahmeschritte

Die vorgeschaltete echte Snapshot-Belegprüfung wurde nach dem grünen 42er-Lauf
lesend ausgeführt. Sie verweigert den Exportnachweis mit
`Missing or escaping capture artifact: capture-manifest.json`, weil noch
keine echte Aufnahme vorliegt. Es wurde dabei kein Androidexport gestartet.
Der [konkrete Sperrbeleg](evidence/evolution_recovery_20261201/final-42/export-proof-blocker.json)
unterscheidet die bestandenen Funktionsgates von dem fehlenden Grafiknachweis.

Der aktuelle GitLab-Zugang antwortete mit HTTP 403 und
`Your account has been blocked`. Eine Ursache außerhalb dieser Meldung ist
nicht belegt. Es wurde kein Ersatzkonto verwendet. Der vorgesehene
Controller muss vor dem späteren Bau die geprüften neuen Controllerbytes
erhalten; diese externe Synchronisierung ist noch nicht erfolgt.

Der lokale Xvfb-Versuch scheiterte vor dem Start der Engine beim Anlegen
seiner Listening-Sockets. Es existiert deshalb keine neue lokale
Godot-Spielaufnahme. Godot 4.7.2 ist vorhanden, die vollständige gepinnte
Android-Toolchain mit den passenden Exporttemplates ist hier jedoch nicht
vollständig vorhanden. Details und Originalausgaben stehen im
[Werkzeug-/Buildbericht](BUILD_CAPABILITY_20261201.md).

Der nächste tatsächliche Produktionslauf muss nach verfügbarem Runner und
funktionierendem Projektzugang den aktuellen gemeinsamen Quellstand,
Controllergleichheit, sämtliche vorgeschriebenen Gates und die echten
Aufnahmen prüfen. Erst danach folgen genau ein QA-APK-Export, Signatur-/ARM64-/
Ressourcenprüfung und unabhängiges vollständiges Rücklesen der gelieferten
Originaldatei. Die Installation und Sicht-/Bedienprüfung auf dem Fold7 bleiben
ein eigener Schritt.

Clinch/Grappling, vollständige Welt-/Tier-/Langzeitsysteme, die vollständige
Motion-Qualitätsfreigabe und die übrigen offenen Masteranforderungen werden
durch diese Teilrunde nicht als abgeschlossen erklärt.
