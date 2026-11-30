# IMPERATHEN — Wiederaufnahme der Nullstand-Integration am 30.11.2026

## Auftrag und Quellstand

Der unterbrochene Transfer wird auf dem isolierten GitLab-Zweig
`integration/nullstand-complete-20261130` fortgesetzt. Ausgangspunkt ist der
vollständige GitHub-Stand `d9cad7507ecd55beb8718e42c954c8b30d295785`, der auf
der gemeinsamen Vier-Chat-Integration `e5e1ae6b356655cd76c1e8cfd09aa74cb9b923eb`
aufbaut. `main` wird nicht zusammengeführt. Private Originalmodelle und
Signierschlüssel sind kein Bestandteil dieses Quellpatches.

Der abgebrochene GitLab-Zweig endete nach Transferabschnitt 28 von 34.
Die restlichen 260 Dateien wurden ergänzt. Bei GitLab-Commit
[`8bb252a4`](https://gitlab.com/Ullmann27/Imperathen/-/commit/8bb252a42987a434f831ffece3fe4eec337a532d)
stimmten alle 6.216 Baumeinträge einschließlich 5.706 Dateien nach Pfad,
Git-Blob-ID, Dateimodus und Typ mit der GitHub-Ausgangsrevision überein.
Es gab keine fehlenden, abweichenden oder zusätzlichen Einträge.
Der maschinenlesbare Nachweis liegt in
`evidence/gitlab_recovery_20261130/source_parity.json`.

Das abgeschlossene CI-/Jugend-Reparaturpaket wurde anschließend mit
[`01088ff5`](https://gitlab.com/Ullmann27/Imperathen/-/commit/01088ff5f49ffb4a80cafcd39b572dec6b9f2eec)
gesichert. Dieser bewusst mit `[skip ci]` markierte Zwischencommit ist
kein abgeschlossener Gesamtbau. Die folgenden Laufzeitkorrekturen und
der aktuelle Architekturindex gehören zum gemeinsamen nächsten Stand.

## Wiedergewonnene Baueingänge

32 originale Spracharchive und zehn unveränderte GitHub-API-Snapshots
wurden wiedergewonnen: insgesamt 42 Dateien mit 14.155.546 Bytes.
Jede Datei ist durch Bytezahl und SHA256 gebunden. Der tatsächliche
[GitLab-Übertragungsjob 18473378394](https://gitlab.com/Ullmann27/Imperathen/-/jobs/18473378394)
meldete `VOICE_INPUT_PUBLICATION_PASS 42 14155546`, nachdem er sämtliche
veröffentlichten Dateien vollständig zurückgelesen hatte.

Der unveränderte bestehende Vier-Stimmen-Validator wurde auch direkt
gegen die veröffentlichte Registry ausgeführt. Historische fehlgeschlagene
Runs behalten ihren ursprünglichen Status. Frühere Sprach- oder
Lipsyncbelege werden nicht zu heutigen Laufzeitergebnissen umetikettiert.
Details stehen in `GitLab-Handoff-20261130.md` und
`evidence/gitlab_recovery_20261130/voice_archive_migration.json`.

Weitere im vorhandenen Bauablauf erwartete Payloads wurden für die
Inventarprüfung tatsächlich heruntergeladen und anhand ihrer bereits
versionierten Pins und Validatoren gelesen: 20 geriggte CharacterCore-/
Owner-Modelle und 35 weitere GLBs aus den Archiven A/B/C. Von diesen
35 installiert der originale Stager 29; sechs alte statische Vorläufer
der geriggten Familien werden ausdrücklich nicht installiert.
Ein erfolgreicher Byte-/Graphvalidator ist keine Bewegungsabnahme.

Die 20 Figuren wurden anschließend tatsächlich in Godot importiert und
an ihre exakten Quelldateien gebunden. Der unveränderte bestehende
`meshy_character_core_test.gd` bestand danach **1.821 Prüfungen ohne
Fehler** über alle fünf Familien und vier LODs, einschließlich Gehen,
Stoppen, nativer Fuß-IK und gefilterter oberer Bewegungsebene. Diese
Kernregression ersetzt keine vollständige Kontakt-, Übergangs- oder
Sichtabnahme. Protokoll, Importbindungen und Prüfsummen liegen unter
`evidence/gitlab_recovery_20261130/additional-meshy-core-result.json`.

## Zusätzliche native Bewegungsdiagnose der 20 Figuren

Der anschließende fokussierte Messlauf wurde tatsächlich ausgeführt:
220 Raw-Clips mit 15.220 Posen bestehen ihre bestehenden Rig-Grenzen;
196 Produktionsclips mit 18.996 Posen wurden über die wirklichen
CharacterCore- beziehungsweise Sextus-/Vibius-Ownerpfade gelesen.
Der Prozess endete nach 90,568 s mit Exit 0 und unverändertem
Quellfingerprint. Es gab keine Samplerfehler; die finalen nativen
Knöchelwerte stimmen exakt mit `FootPlacement.solved_ankle` überein.

**Das numerische Produktionsgate besteht dennoch nicht.** Beobachtet
wurden bis zu 1,970227 m kontinuierlicher Sohlen-Slip, 13,7498 mm
Owner-Fallpenetration bei 10 mm Grenze, native Übergänge von
0,309573 m und 36,4803° bei Grenzen von 0,06 m und 20°, sowie 36
gefrorene Block-/Attack-/Hit-Kommandos. Die maximale Bonegeschwindigkeit
beträgt 18,5744 m/s bei 12 m/s Grenze. Die größte ausdrücklich als
diskrete Sekantenschätzung bezeichnete Loopgrenze liegt bei 30,854 mm
gegenüber 30 mm. Die 173 aggregierten Fehlerbeiträge sind wegen
Mehrfachzuordnungen kein Zähler unabhängiger Bugs.

156 tatsächliche native Graph-Wraps und die erste ausgewertete Pose
nach jedem Kommando sind im Messbeleg enthalten. Ein bestandener
Prozess, die zuvor bestandene Kernregression und die Raw-Rig-Prüfung
sind keine Freigabe dieser Produktionsbewegung. Für diese 20 Modelle
wurde der Renderadapter kompiliert, aber noch keine neue Bildserie
aufgenommen. Methodik, Grenzen und reproduzierbare Nachweise stehen
in `Motion-Adapter-Handoff-20261130.md` und im Unterverzeichnis
`evidence/gitlab_recovery_20261130/motion_adapters/`.

## Behobene Jugendfehler und Grenzen der Nachweise

Die Fallanimation hatte bei gleichzeitigem Bodenkontakt gegenläufige
Beinbewegungen. Eine gemeinsame Verschiebung des Beckens konnte diese
Bewegungen nicht ausgleichen. Der bestehende Grounding-Pass erhält
deshalb eine auf das verifizierte Originalrig begrenzte Korrektur der
vier Hüft-/Knierotationsspuren. Andere Animationen, Falldauer,
Gelenklängen und Geometrie bleiben erhalten.

Die nachgewiesenen starken Dehnungen der unteren Tunika werden in der
vorhandenen Ableitungspipeline durch minimale Änderungen der bestehenden
positiven Hautgewichte an den betroffenen Nahtpunkten korrigiert.
LOD0 verändert 25 Punkte, LOD1 14 Punkte; LOD2/3 benötigen keine solche
Änderung. Gelenkzuordnung, Geometrie und ursprüngliche Binärpräfixe
bleiben erhalten. Die **aktive Gewichtung der Ableitung wird geändert**;
sie wird nicht als unveränderte Originalgewichtung bezeichnet.

Tatsächlich ausgeführte, begrenzte Prüfungen:

- Die acht finalen GLBs bestehen den SHA256-gebundenen CPU-Fallreadback
  bei 60 und 120 Hz. Höchstes gemessenes Sohlenrutschen: rund 8,78 mm
  bei unveränderter Grenze von 15 mm.
- Die echte Godot-4.7.2-Probe liest alle acht importierten Modelle,
  40 kritische Clips und 2.480 Posen. Sie meldet keine verletzte
  Hautkantengrenze. Höchstes gemessenes Sohlenrutschen in den
  untersuchten Fallclips: 11,24 mm; größte gemessene Bodendurchdringung:
  6,49 mm bei 10 mm Grenze. Diese Probe misst keine vollständigen
  Laufkontakt- oder Übergangsserien für alle anderen Aktionen.
- Der bestehende Jugendtest besteht 171.039 Kontrollen ohne Fehler.
  Seine Fixture wurde zuvor an die tatsächliche Produktionskonvention
  angepasst: Kapselzentrum 0,9 m über Boden, sichtbares Modell mit dem
  vorhandenen Offset von −0,9 m. Der ursprüngliche Fehlversuch bleibt
  als eigener historischer Befund erhalten.
- Zwei echte Desktop-Aufnahmen zeigen Lauf, Frontkick, Sidekick und
  Fall für die beiden LOD0-Outfits. Aufgenommen wurden jeweils
  194 Godot-Bilder mit 60-Hz-Simulation und 30 Bildern/s Aufnahme.
  Das ist kein Android-Bildraten- oder Gerätebeleg und keine vollständige
  Abnahme aller LODs, Szenarien und Übergänge.

Die dauerhaften Produzenten liegen unter
`prototype/tests/youth_motion_constraints_test.gd`,
`prototype/tests/youth_motion_constraints_review.gd` und
`tools/characters/capture_youth_constraints.py`.
Die älteren 888 Erhaltungschecks betreffen einen früheren Fallkandidaten
vor dem abschließenden Gewichtspass; sie werden nicht als identischer
Finalbyte-Nachweis ausgegeben.

## Laufzeitanschluss und Inventar

Vier vom bisherigen APK-Aufbau bereits vorausgesetzte Workplace-Dateien
fehlten in der gemeinsamen Quellrevision. Der vorhandene Routen-Baker
war bereits vorhanden und wird ergänzt. Die Rekonstruktion verwendet
weiterhin `WorldModel`, `VillagePopulation`, `MissionRoute` und die
bestehende CharacterCore-Bewegung. Es entsteht keine zweite Save- oder
Bewegungsautorität.

Die Original-GLBs der Taberna und Fabrica bleiben bytegleich. Der
Offline-Bake übernimmt sämtliche 75.818 beziehungsweise 67.267
Dreiecke in die abgeleitete sichtbare Geometrie und Kollision.
Zugänglichkeit wird mit echten Körpern und der Originalfigur geprüft;
eine freie Rasterzelle allein gilt nicht als begehbarer Durchgang.
Notwendige Korrekturen an einer abgeleiteten Szene müssen sichtbare
Geometrie und Kollision gemeinsam betreffen und im Bake dokumentiert sein.

Der dritte vollständige native Workplace-Lauf besteht **2.477 Kontrollen
ohne Fehler**. Er verwendet die echte Produktionswelt und verpflichtend
die importierte zivile Originaljugend. Alle elf Innenräume werden
physisch erreicht; beide vorhandenen Bewohner gehen über die Westbrücke
und zurück. Auch der vollständige Wiederanschluss eines alten
Spielstands besteht. Gemessen wurden 78,83 m Player-Weg und maximal
1,467 m/s. Laufzeit: 164,74 s, Spitzen-RSS: 829.312 KiB. Der aktuelle
Taberna-Bake enthält 23 gebundene Knotenüberschreibungen aus drei
vollständigen Möbelgruppen; alle ursprünglichen Dreiecke bleiben erhalten.

Die anschließenden bestehenden Regressionen bestehen ebenfalls:
`village_collision` mit 191 Kontrollen ohne Fehler und
`npc_behavior_world` mit 63 bestandenen Kontrollen. Die vorherigen
fehlgeschlagenen beziehungsweise mit SIGKILL abgebrochenen Versuche
werden nicht nachträglich als erfolgreich gewertet. Die neuen Belege
liegen unter `evidence/gitlab_recovery_20261130/workplaces/workplace-runtime-03.log`
und dem zugehörigen Prozessprotokoll. Ein gesamtes Spiel-/Android-Gate
ist damit noch nicht ersetzt.

Der gemeinsame Runner erhält für diesen umfangreichen Test einen
expliziten Prozessrahmen von 300 s. Grundlage ist der tatsächlich
gemessene 164,74-s-Lauf ohne beschleunigtes `--fixed-fps`; der bisherige
allgemeine 120-s-Prozessrahmen wäre dafür zu kurz. Die physikalischen
Assertions, Körpermaße und Qualitätsgrenzen ändern sich dadurch nicht.

Die Inventarprüfung hatte außerdem bereits im Ausgangsstand nicht
klassifizierte Laufzeitskripte und Modelle. Die Zuordnung erfolgt nach
den tatsächlich benutzten vorhandenen Autoritäten. Bewegte Karren,
Brunnenausrüstung und in der Hand geführte Gegenstände werden nicht
als statische Dekoration durchgewinkt. Noch fehlende Messproduzenten
und Sichtabnahmen bleiben offene Pflichten.

Die neu angeschlossene echte Germanen-Messstrecke legt außerdem
bestehende Kontaktfehler offen: Die Death-/Shoot-Proben überschreiten
die unveränderte 15-mm-Grenze, im schlechtesten Fall mit 151,09 mm.
Eine gesondert korrigierte Far-Vergleichsfixture entfernt einen
unzulässigen Vergleich während einer Clipüberblendung. Danach bleibt
beim Skirmisher ein tatsächlicher Sprung von 40,652 mm gegenüber
40 mm Grenze offen. Diese Befunde stehen in
`evidence/gitlab_recovery_20261130/tribal_diagnostic_findings.json`;
sie werden nicht als bestanden ausgewiesen.

Sieben exakt benannte, nicht als Spielressource referenzierte
Blender-Autorenquellen bleiben im Repository erhalten und werden in
allen drei Exportpresets ausdrücklich ausgeschlossen. Es gibt keine
pauschale Freigabe für neue `.blend`-Dateien. Der statische Graphparser
erlaubt nur konkret geprüfte nicht bewegende Godot-/glTF-Metadaten;
Animationen, Skins und unbekannte bewegende Attribute bleiben gesperrt.

## Drei getrennte simulierte Prüfschritte

### Godot Architect — Vertragsprüfung

Geprüft werden die vorhandenen WorldModel-/Save-Zuständigkeiten,
Node-Anschlüsse, ursprünglichen Bewohneridentitäten, CharacterCore-
Adapter, Gebäudekollisionen und der Anschluss an dieselbe MissionRoute.
Der gemeinsame Laufzeitgraph und der Architekturindex müssen den
tatsächlich versionierten neuen Dateien entsprechen.

### Bug-Hunter/QA — Befundprüfung

Die Prüfung unterscheidet Originalbytes, abgeleitete Geometrie,
CPU-Messung, tatsächlich importierte Godot-Ressourcen, gerenderte Bilder
und Geräteabnahme. Ein Exitcode 137 wird als abgebrochener Versuch
aufbewahrt. Ein gezielter erfolgreicher Test ersetzt keine vollständige
gemeinsame Regression. Prüfgrenzen und negative Kontrollen bleiben aktiv.

### Lead Integrator — Zusammenführung und Übergabe

Nur explizit geprüfte Quellpfade werden versioniert. Private GLBs,
Signierdaten und `.godot`-Caches werden nicht übernommen; `.uid`-Dateien
werden nicht manuell erzeugt oder verändert. Nach dem Erfassen neuer
Laufzeitdateien im Git-Index wird `ARCHITEKTUR_INDEX.md` regeneriert,
der Generatortest ausgeführt und seine Aktualität geprüft. Anschließend
muss der echte GitLab-Gesamtlauf die tatsächliche neue Commitrevision
verwenden. Diese drei Simulationen ersetzen keine Engine-Ausführung.

## Freigabestatus

Der Quellen- und Eingangsdatentransfer ist belegt. Die neue CI erhält
den vollständigen ursprünglichen Workflow samt unabhängigen
Release-Gates; ein fehlgeschlagenes Gate bleibt ein Fehlschlag.
`quality/motion_reviews.json` enthält keine erfundenen Abnahmen.
Noch offene konkrete Aufgaben, darunter die physische Fold7-Abnahme
von Marcus und weitere Bewegungs-/Kontaktprüfungen, bleiben sichtbar.

Ein APK wird erst nach dem tatsächlich erfolgreichen gemeinsamen
Build-, Bewegungs-, Sprach-, Payload- und Signaturablauf als technischer
Prüfbau erzeugt. Ein solcher Prüfbau wäre weiterhin von einer vollständig
abgenommenen Nutzerlieferung zu unterscheiden. Dieser Bericht behauptet
weder eine bereits erzeugte aktuelle APK noch einen physischen Gerätetest.
