# AETERNA EVOLUTION – Anforderungsabgleich des Unterstützungs-Chats

## Herkunft und Aussagegrenze

Quelle ist Heinz' Nutzernachricht „MASTER-AUFTRAG IMPERATHEN – OPERATION AETERNA
EVOLUTION“ vom 30.11.2026, 20:12:06 UTC, im vorherigen Chat
„Imperathen Fehlerkorrektur 1“. Die verbundene Verlaufssuche bestätigte 28
Abschnitte und lieferte auf gezielte Abschnittsabfragen die nachfolgenden
Anforderungen. Der vollständige unveränderte Originaltext wurde dem Support
nicht übergeben. Dies ist deshalb ein vorläufiges inhaltliches Arbeitsregister,
keine behauptete wortgetreue oder abschließend vollständige Promptkopie.

Stand: **01.12.2026, nach der bestandenen gemeinsamen Wiederholung: 42/42
Pflichtgruppen, Exit 0, Quell- und Ressourcenbytes unverändert.** Dieses Register
berücksichtigt die vorhandenen Teambelege. Implementierung, regulärer Import,
native Funktionsprüfung, Python-Vertragstest und grafische beziehungsweise
Geräteabnahme bleiben getrennte Aussagen. **Keiner der 28 Gesamtabschnitte wird
hier als vollständig abgenommen erklärt.**

Der gemeinsame Runtimequellbaum `5e9ed908917d7871144bbddb0e5de5e97c84c4cf`
ist lokal unter `6818a4eb19aa1f2c7027e1d0d7bfaa988ea4b195` geprüft und auf
GitHub unter `129d5edd90376f2dd670c49d681b38328a4c733f` gesichert. Die
[Quellidentität][source] belegt denselben Tree und dieselben geordneten Eltern,
keine identische Commit-ID. Materialisierte Produktionsressourcen sind in den
jeweiligen Laufquittungen zusätzlich gebunden. Der nachfolgende Checkpoint
`0bdfc1fd04dcec40a96cd0e0f12b425a44c64ac8`, Tree
`79790f8e2260f7fb9b82138ffa36b63c7ba85d31`, enthält auch den korrigierten
Actiontest und den Capturetransport. Auf ihm besteht die gemeinsame Wiederholung;
derselbe Tree ist auf GitHub unter `e0d983af42fd11feb3e231ce5e9f274b1fb688d7`
gesichert. Der Lauf bindet den tatsächlichen Ressourcenfingerprint
`bb47f1a611801faba88b454b099df78d84cd530bff2fdda0aa4bf7cbc63c5770`.

Der [erste 42er-Lauf][cohort] ergab **40 grüne und zwei rote Gruppen**:
`action_world` erwartete den Kampfstart noch synchron, `qa_city_routes` traf
auf veraltete Stadt-Kollisionsinputs. Der stärkere [Actionnachlauf][action]
besteht inzwischen mit **538 Kontrollen**, die kanonisch erneuerten Stadtinputs
mit **zehn Layouttests**, **648 Objekten / 647 Collidern ohne Matchfehler** und
grünen nativen [Stadtwege-][city-routes] und [Werkstattfolgeprüfungen][workplaces].
Die Originalrotlogs bleiben erhalten. Danach wurden alle 42 Gruppen erneut
gemeinsam seriell geprüft: 42 bestanden, keine scheiterte. Die
[finale Quittung](evidence/evolution_recovery_20261201/final-42/summary.json)
belegt den Abschluss und die unveränderten Eingänge über 367,04 Sekunden
Prüfgruppenlaufzeit. Dies ist keine Geräte-FPS- oder Grafikmessung.

**Weiterhin nicht vorhanden:** neue APK, tatsächliche Evolution-Renderaufnahmen,
vollständige Motion-Qualitätsfreigabe und Fold7-Geräteabnahme. GitLab meldet
HTTP 403 mit Kontoblockade; der lokale Xvfb-Versuch scheiterte vor Enginebeginn.
Diese Grenzen werden nicht erneut sondiert oder als Produktprüfung gewertet.
Der [aktuelle Integrationsbericht][next] führt Belege und nächste Schritte zusammen.

## Abschnitte und tatsächlicher Arbeitsstand

| Nr. | Aus dem Auftrag extrahierte Anforderungen | Tatsächliche Abdeckung / verbleibende Arbeit |
|---:|---|---|
| 1 | Professionelle interdisziplinäre Weiterentwicklung, sichtbare spielbare Qualitätssteigerung und glaubwürdiges lebendiges RPG; kein Abschlussrelease; Vorbilder prinzipienbezogen nutzen, keine unzulässigen Kopien. | Konkrete Teilverbesserungen für Wasser, Dialogkamera, Jugendkampf und Prolog sind implementiert und nativ belegt ([Integration][next]). Die natürliche sichtbare Wirkung, Gesamtqualität und vollständige Spielabnahme bleiben offen; kein Abschlussrelease. |
| 2 | Bestehende Entwicklung aus GitHub, GitLab, PRs/Zweigen, lokalen Ständen, Drive, Asset-/Produktionswerkzeugen, Sicherungen und Anweisungsdateien übernehmen; AETERNA, PRIMA, GENESIS, CharacterCore berücksichtigen. Vergleichsstand bd4b711 / 0.8.0-cloud-20261130.4 von neueren Entwicklungsständen unterscheiden. | 92cf0907 und 6caff0ef sind additiv zusammengeführt; der gemeinsame Tree ist auf GitHub gesichert ([Quellidentität][source]). Originalfiguren und Weltinputs wurden mit bestehenden Werkzeugen materialisiert und regulär importiert ([Ressourcen][next]). Die vollständige Promptkopie und eine inhaltliche/visuelle Vollprüfung sämtlicher Archive und Zweige fehlen weiterhin. |
| 3 | Autonom und kritisch entscheiden, Ursachen statt Symptome beheben, Entscheidungen technisch begründen; implementierte, gemessene und ungeprüfte Sachverhalte unterscheiden; technische Tests ersetzen keine visuelle/spielerische Abnahme. | Die frühe Wasserbuchung ist mit echter Hauptszene bei Animationszeit null reproduziert; Vorher-/Fixbytes und vollständige Wiederherstellung sind gebunden ([Negativkontrolle][camera]). Erste rote Integrationslogs bleiben erhalten. Teilprüfungen und technische Infrastruktur werden ausdrücklich nicht als Sicht- oder Gesamtfreigabe ausgegeben. |
| 4 | Alle Implementierungen nach Integrations-/Aktivierungs-/Androidstatus klassifizieren; PRs ab AETERNA FINAL einschließlich #218–#222 prüfen; Abhängigkeiten und bessere Kinder-, Bewegungs-, Wasser-, Kampf- und NPC-Versionen suchen. Szenen, Ressourcen, Animationen, Skeletons, Imports, UIDs, Exportfilter/PCK, Auswahl, Fallbacks und LOD prüfen; geschützt und nachvollziehbar integrieren. | Die bisherigen Kamera-, Wasser-, Bewegungs-, Kampf- und Prologbeiträge befinden sich im gesicherten gemeinsamen Quellbaum; erste native Integration und danach gezielte Reparaturen sind belegt ([Quellen][source], [42er][cohort], [Action][action]). Der Status der gemeinsamen Wiederholung steht oben; APK-/PCK-Aktivierungsprüfung und Vollprüfung aller genannten PRs oder Zweige bleiben offen. |
| 5 | Anfangsmission als zusammenhängenden Ablauf aus Vorspann, junger Figur, Familie/Elternhaus, Dorf/Kinder, Brunnen, Dialogen, Schmiede, Training, Übergängen, Kamera, Bewegung, Atmosphäre, Licht, Ton und Geschichte überarbeiten. Bestehende Story rekonstruieren, nichts Widersprüchliches erfinden. | Die echte Hauptszene durchläuft I-01 bis Marcus: Wasser, Frühstück, Finale, Save, neu aufgebaute Szene, Continue, Aurelia und opening/i03_vid_a; 55 Kontrollen, 101,0 Meter reguläre Bewegung. Der ergänzende Funktionstest besteht mit 277 Kontrollen ([Ablauf][camera]). Die anschließende vollständige Schmiede-/Trainingsgeschichte und die zusammenhängende Bild-, Ton- und Spielabnahme bleiben offen. |
| 6 | Unsichtbaren Jungen am Brunnen über Spawn/Zeitpunkt, Missionszustand, Hierarchie/Sichtbarkeit, Modell, Animation, Position, Boden/Kollision, Kamera/Verdeckung, Culling/LOD, Navigation, Interaktion und Dialog-Gameplay-Übergang untersuchen; lebendige wahrnehmbare Figur, geeignete bessere Archivversionen berücksichtigen. | Schulter-/Kollisionskamera, Brunnen-Director und gewöhnlicher Marcus-Dialog sind integriert. Die neu rekonstruierte adaptive Spine-Komposition mit 12–16 Prozent Augenhöhe besteht den unveränderten 140er-Test einschließlich realer Dialogrechtecke, Dichtefälle und Kamerarückgabe ([Beleg][camera]); unmet_companion_ground ist im ersten 42er grün. Geprüft sind Augenanker und Rumpf-Referenzpunkt, keine gesamte Hautsilhouette. Vollständige Spawn-/LOD-/Figuren- und sichtbare Geräteabnahme bleiben offen. |
| 7 | Wasserholen vollständig: Annäherung, Ausrichtung, Blick, Greifen, Schulter/Oberkörper, Gefäßposition, Wasseraufnahme, Gewicht, Anheben, Griff/Haltung, Transport/Verwendung und Rückkehr zur Fortbewegung. Hand-IK, Finger, Ellenbogen, Fußkontakt, Rhythmus, Wasser, Gefäßkollision, Clipping und Übergänge prüfen; keine schwebenden oder teleportierenden Gefäße. | Annäherung und Bedienplätze laufen über den bestehenden Spielercontroller. 41 Wasser-/Bewegungskontrollen sowie der echte I-01-Weg belegen Abschluss und Abbruch; dort dauert Wasserholen 1.623 Takte bei 60 Hz. WorldModel bucht erst nach tatsächlichem Abschluss genau einen Erfolg; Pause, zweiter Befehl, Abbruch, Save/Continue und wiederholte Meldungen sind geprüft ([Wasser][camera]). Finger, Clipping, Gefäß-/Körperkontakte und natürliche Gesamtwirkung benötigen weiterhin echte Bildfolgen und Sichtprüfung. |
| 8 | Gemeinsames hochwertiges Humanoiden-Bewegungssystem mit anatomischer Anpassung; Kinder nicht bloß skalierte Erwachsene. Idles, Bewegungsarten, Beschleunigung, Bremsen, Richtungen, Drehungen, Körperbewegung, Gewicht und Schrittlängen; Synchronität von Animation, Weltbewegung, Root Motion, Navigation, Körper und Kollision ohne Doppelbewegung. | Die übernommenen CharacterMotion-/VillagePerson-Pfade und ihre Locomotion-/Stützprüfungen sind im gemeinsamen Code aktiv; locomotion_regression, evolution_locomotion und youth_authored_support gehören zu den grünen Gruppen des ersten 42ers ([Lauf][cohort]). Das ersetzt weder die vollständige Motion-Qualitätsmessung noch die anatomische und visuelle Abnahme aller Alters-/Modellfamilien. |
| 9 | Schweben, Einsinken, Foot Sliding und instabile Standphasen ursächlich beheben; Foot Placement/Locking, Bein-IK, Bodenabtastung, Becken-, Kontakt-, Hang-/Stufenanpassung und CharacterBody-Kollision. Motion-Gate-Befunde reproduzieren/schließen; unterschiedliche Untergründe messen. | Original-Stütz-/Hautprüfung, Kampfkontaktdaten und Brunnenkontaktmessungen liegen als begrenzte native Teilbelege vor ([Kampf][next], [Wasser][camera]). Der erste 42er bezeichnet die umfassende Motionmessung ausdrücklich als not_run_selected_subset. Vollständiges Foot-Sliding-/Hang-/Stufen-/Untergrund-Gate und grafische Kontaktabnahme bleiben offen. |
| 10 | Seitlichen Blick über Modellachsen, Rest Pose, Knochen, Retargeting, Blends, Look-at, Zielprioritäten, Kamerabezug, Bewegung, überlagerte Zustände und Rotationsübergänge untersuchen. Körper-, Bewegungs-, Blick-, Kamera-, Kampf- und Dialogrichtung sauber trennen; natürliche Blickrückkehr und keine extreme Halsrotation. | Die vorhandene HeadGaze-/CharacterMotion-Integration ist im gemeinsamen Baum erhalten. Die Dialogkamera liest echte Gaze-/Spineanker und übernimmt keine Kopf- oder Bewegungsautorität; ihr Eintritt und ihre Freigabe sind nativ geprüft ([Kamera][camera]). Eine vollständige Ursachen- und Sichtprüfung sämtlicher Blickrichtungen, Halsgrenzen und Bewegungs-/Kampfblends bleibt offen. |
| 11 | Stillstand/Gehen/Joggen/Sprint, Geschwindigkeit, Richtungswechsel, Bremsen, Kurven, Schrittfrequenz/-länge, Arme, Hüfte, Oberkörper und Phasensynchronisierung verbessern. Laufzeitdaten und Einzelbilder nutzen; geeignetes Blending mit präziser Steuerbarkeit. | Locomotion- und Evolution-Locomotion-Prüfungen bestehen im ersten 42er; 720 Kampf-Eintritts-/Abbruchkontrollen berücksichtigen beide Originaloutfits und Stillstand/Gehen/Laufen ([Kampf][next], [Lauf][cohort]). Durchgehende Bewegungsbildfolgen, natürliche Gewichtsverlagerung und die vollständige Motion-Qualitätsfreigabe bleiben offen. |
| 12 | Arena und unbewaffneten Kampf einschließlich Schlägen, eigenständigen Ellenbogen, Knien, Tritten, Kopfstößen, Abwehr, Kontern, Clinch, Greifen, Befreiung, Würfen, Boden-/Aufsteh- und Trefferreaktionen prüfen. Alters-/Kontextangemessenheit, bestehende Kampfautorität, framegenaue Treffer; Grappling mit Raum-/Phasensynchronität, Kontakten, IK, Fingern, Reaktionen, Unterbrechungen und Kollisionsschutz. | Eigene Profile der Originaljugendlichen, gemessener Eintritt und Presenter sind integriert: 424 Profil-, 720 Eintritts-/Abbruch- und 984 Presenter-Kontrollen; 45 Technik-/Rigtracks und 18 Guards wurden nativ verglichen ([Kampf][next]). Der asynchrone Actionweg besteht gezielt mit 538 Kontrollen, 29 tatsächlichen Starts und 27 nach Continue erhaltenen Treffern ([Action][action]). Kohortenstatus siehe oben; visuelle Kampfqualität und vollständiges Clinch/Grappling bleiben offen. |
| 13 | Alle vorgesehenen Figuren/Altersstufen und tatsächliche Spielverwendung prüfen; Anatomie, Gesichter, Augen, Haut/Kleidung/Haare, Hände, Rigging, Skin Weights, Gelenke, Ausdruck, Clipping, Texturen/Materialien. Erkennbare Identität über Altersstufen; Android-kompatible hochwertige Darstellung in Godot beurteilen. | Zivile und gerüstete Originaljugendliche sowie Marcus sind regulär materialisiert/importiert und in echten Tests geladen. Der I-01-Report bindet aktive Originaldatei, instanziierten Szenenpfad, Rawhash, LOD, Skinmeshes und Bones an Übergabe/Continue/Marcus; Eltern nutzen die vorhandenen versionierten Civilian-Körper, keinen behaupteten optionalen Anatomiekandidaten ([Figurenbeleg][camera]). Alle Altersstufen, Gesichter, Hände, Materialien und sichtbare Deformation sind damit nicht vollständig abgenommen. |
| 14 | Bewohntes Dorf mit Tagesabläufen, Schlaf, Arbeit, Mahlzeiten, Wasserholen, Gesprächen, Handel, Handwerk, Familie, Freizeit, Wetter-/Spielerreaktionen, Persönlichkeit, Beziehungen, Erinnerung, Bedürfnissen und Zielen. Schlaf-/Zeitlogik und Nachtbeleuchtung prüfen; vorhandene Utility-AI, Smart Objects und Navigation nutzen. | Der vormals unbekannte Marcus hat einen nativen Bodenpfad-Nachweis; der vollständige I-01-Weg erreicht reale Bewohner bei fortschreitender Weltzeit ([Lauf][cohort], [Mission][camera]). Tages-/Nachtleben, Bedürfnisse, Persönlichkeit, Beziehungen und sämtliche Wetter-/Spielerreaktionen bleiben eigenständige offene Abnahmen. |
| 15 | Valdora, Schmiede, Taberna und begehbare Gebäude/Objekte prüfen; aktuelle Revisionen in Katalog/Szenen integrieren; Qualität, Maßstab, Pivot, Kollision, Begehbarkeit und Interaktionen. | Originale Taberna/Fabrica-R4-Inputs, normaler Import, Offlinebakes und Wegeraster sind wiederhergestellt ([Integration][next]). Veraltete Stadtinputs wurden kanonisch neu erzeugt: zehn Layouttests, 648 Objekte/647 Collider, null Matchfehler ([Bau][city-build]); qa_city_routes und authored_workplaces bestehen danach nativ ([Stadt][city-routes], [Werkstätten][workplaces]). Sämtliche Gebäude, Interaktionen und sichtbare Raumqualität sind weiterhin nicht vollständig abgenommen. |
| 16 | Vorspann „Drei Legionen im Regen“ mit glaubwürdigen Legionären, Ausrüstung, Formationen, Regen, Licht, Landschaft, Kamera, Musik/Akustik, LOD/Instancing/Animation und Gameplayübergang; keine starren, identischen oder schwebenden Soldaten. | Prologfiguren, Kommandanten und Stoffwind folgen der vorhandenen Filmuhr; Pause und Übergabe des Sturm-Environment sind integriert. I-00-Bühne 439, Wetter 63 und OpeningDirector 455 Kontrollen bestehen ([Prolog][next], [Wetter][weather], [Director][director]). Gerenderte Legionärs-/Regen-/Lichtsequenzen, Klangwirkung und vollständige sichtbare Prologabnahme fehlen. |
| 17 | Vorhandene Pferdeproduktionen integrieren und Rig, Gangarten, Halt, Richtungswechsel, Auf-/Absteigen, Reiterhaltung, Zügel-/Sattel-/Hand-/Beinkontakte, Hänge, Kollisionen und Übergänge prüfen. Weitere Tiere mit glaubwürdigen Ruhe-, Lauf-, Flucht-, Fress- und Verletzungsanimationen. | horse_rig gehört zu den grünen Gruppen des ersten 42ers. Der Angriffseintritt wird beim Aufsteigen beziehungsweise angenommenen Ortswechsel abgebrochen, während die Sitzpose erhalten bleibt ([Lauf][cohort], [Abbruch][pending]). Vollständige Gangarten-, Reiterkontakt-, Hang-, Tier- und Bildabnahme bleibt offen. |
| 18 | Waffenarten, berittenen Kampf, Zielerfassung, Kampfkamera, Gegner-/Begleiter-KI, Gefolge, Gruppen, Formationen und Legionen prüfen; Positionen, Griffe, Finger, Animationen, Treffer und Übergänge. Bestehende Autoritäten erhalten, keine doppelten Treffer; fertige Companion-/Squad-Arbeiten integrieren. | Gemessene Kampfprofile und Guards sowie die Vorbereitung ohne vorzeitige Domainkosten/Treffer sind abgesichert; der stärkere Actiontest prüft Kontaktgrenze, Wand, Pause und Continue ([Kampf][next], [Action][action]). Berittener Kampf, alle Waffenarten, Gefolge-/Gegner-KI, Gruppen, Formationen und Legionen sind damit nicht vollständig geprüft. |
| 19 | Handwerk, Handel, Wirtschaft, Berufe, Landwirtschaft, Ressourcen, Politik, Diplomatie, Fraktionen, Militär, Städte/Bevölkerung, Beziehungen, Freiheit/Lebenswege, Entwicklung und Geschichte fortsetzen. Grundlagen ab 58 v. Chr., Valdora/Aquileia und geplante Regionen; zuerst unmittelbar spielbare Kerninhalte verbessern. | Bestehende Domain-, Kampagnen-, Missions- und Weltbehörden wurden erhalten; domain und campaign_bible gehören zu den grünen Gruppen des ersten 42ers ([Lauf][cohort]). Diese Runde priorisiert konkret spielbare Fehler und erklärt Wirtschaft, Politik, Lebenswege, Langzeitwelt und alle übrigen Fachsysteme nicht für fertig. |
| 20 | Tatsächliche Weltgrafik einschließlich Terrain, Landschaft, Vegetation, Wege, Gebäude, Wasser, Himmel, Licht/Schatten, Nebel, Wetter, Tageszeit und Figuren verbessern. PBR-/Detailverfahren, Instancing/MultiMesh, Variation, Wind, LOD und Proxies auf Godot-/Androidverträglichkeit prüfen. | Originale Weltressourcen, Workplacebakes und 30 Vegetationsatlanten aus dem kanonischen Baker sind materialisiert und regulär importiert; vegetation_safe ist im ersten 42er grün ([Ressourcen][next]). Dies belegt Ressourcen-/Laufzeitpfade, keine sichtbare Landschafts-, PBR-, Wetter-, LOD- oder Android-Grafikqualität. Neue Evolution-Renderaufnahmen fehlen. |
| 21 | Skalierbare Profile Leicht/Ausgewogen/Hoch/Ultra am vorgesehenen High-End-Androidziel; CPU/GPU, Frame-Times/FPS, Speicher, Ladezeit, Shader, Lecks, Temperatur, Akku, Draw Calls, Geometrie, Texturen, NPCs, Animation und Physik messen; keine unbelegten Leistungsversprechen. | Viewport-/Dichtefälle einschließlich vergrößerter Dialog-UI sind geometrisch geprüft ([Kamera][camera]). Es gibt keine aktuelle Fold7-, CPU/GPU-, Frame-Time-, Speicher-, Thermik-, Akku- oder langfristige Profilmessung. Headless-Laufzeiten werden nicht als Geräte-FPS ausgegeben. |
| 22 | Bestehenden GitLab-Build- und Paketregistrierungsweg auf dem neuesten geprüften Quellstand nutzen; passenden Schlüssel, vollständige APK-Prüfung, einzelne direkt downloadbare Datei, kompletten Rückdownload, Größen-/SHA-256-Abgleich und unabhängige Originalsicherung. Downloadfehler ohne Neubau beheben; fünf neueste geprüfte APKs behalten. | 42 native Pflichtgruppen und verbindliche echte Capturebelege sind vor dem Kandidatenexport angeschlossen; fehlende oder ungebundene Belege sperren die Veröffentlichung ([Integration][next], [Capturetransport][transfer]). Neue APK, ARM64-/PCK-/Signaturprüfung, Rückdownload und neue Retentionsausführung fehlen. GitLab ist mit HTTP403/Kontoblockade gesperrt; lokale Toolchain-/Framebuffergrenzen stehen im [Buildbericht][build]. |
| 23 | GitHub führend, GitLab unabhängige Integration/Prüfung/Produktion; regelmäßig alle Quellen, Assets, Produktionsdateien, Werkzeuge, Nachweise und Referenzen sichern. SESSION_HANDOFF mit tatsächlichem Stand, Änderungen, Commits/PRs, Fehlern, Tests, offenen Integrationen, nächsten Arbeiten und APK-Stand fortführen. | Der gemeinsame Runtimebaum ist mit unterschiedlicher lokaler/veröffentlichter Commit-ID, aber identischem Tree nachvollziehbar auf GitHub gesichert ([Quellidentität][source]). Vorher-/Fixquellen, Originalrotlogs, Eingangsmanifeste und Übergaben liegen vor; der Folgetest-/Controllercheckpoint ist separat ausgewiesen. GitLab-Synchronisierung und unabhängige Prüfung derselben Revision bleiben offen ([Integration][next]). |
| 24 | Sinnvolle technische, Ressourcen-, Signal-/NodePath-, Animations-/Rigging-, Physik-/Navigation-, Motion-, Kampf-, Missions-, Integrations-, Android-/APK-/Signatur- und Laufzeitprüfung. Mehrere Blickwinkel; Bewegungssequenzen/Einzelbilder und Kontaktmessungen, Screenshots allein genügen nicht. | Die 42 Pflichtgruppen sind implementiert; erster gemeinsamer Lauf 40/42, anschließend grüne gezielte Action-/Stadt-/Werkstattnachläufe ([Kohorte][cohort], [Action][action], [Stadt][city-routes]). Wiederholung siehe aktuellen Status oben. Capture verlangt echte gebundene Bildfolgen/MP4; 41 Python-Transportprüfungen bestehen mit ausdrücklich synthetischen Transferfixtures ([Transport][transfer]). Keine Summe älterer Einzeltests ersetzt vollständige Motion-, Bild-, Android-, Signatur- oder Geräteabnahme. |
| 25 | Drei inhaltlich sinnvolle Runden: vollständige Integrationsprüfung; unabhängige kritische technische/gestalterische Gegenprüfung und Reparatur; tatsächliche Spiel-/Buildabnahme samt APK-Inhaltsnachweis. Betroffene Prüfungen nach Änderungen wiederholen; keine Wiederholung ohne Erkenntnisgewinn. | Native Negativkontrollen, Ursachenprüfung, Quellvergleich, erste gemeinsame Kohorte und gezielte Reparaturnachläufe sind dokumentiert ([Wasser][camera], [Action][action], [Kohorte][cohort]). Die vollständigen drei geforderten Runden einschließlich unabhängiger gestalterischer Gegenprüfung und tatsächlicher Spiel-/APK-Abnahme sind noch nicht abgeschlossen. |
| 26 | Nullstand nur bei abgearbeiteten oder nachvollziehbar behandelten verbindlichen überprüfbaren Arbeiten. Keine fehlenden Integrationen, sichtbaren P0-Mängel, fehlgeschlagenen Prüfungen oder nicht in APK enthaltenen Verbesserungen verschweigen; externe Hindernisse gesondert ausweisen. | Kein Nullstand erklärt. Die ursprünglichen roten Befunde sind unverändert erhalten; erfolgreiche Reparaturnachläufe sind getrennt zugeordnet. Vollständiger Promptabgleich, Motion-/Sicht-/APK-/Gerätenachweise und externe Hindernisse bleiben sichtbar offen ([Status][next]). |
| 27 | Nach substanziellem Fortschritt installierbare vollständig geprüfte ARM64-APK direkt liefern; Vergleich mit Vorversion samt Quelle, Version, Zweigen, Funktionen, Fehlern, Qualitätsverbesserungen, Tests, offenen Befunden, Größe, Hash und Signatur. Implementiert/getestet/visuell geprüft/ungeprüft trennen. | Keine neue APK erzeugt oder geliefert; kein alter Kandidat wird als neue Integration ausgegeben ([Quellen][source], [Buildgrenzen][build]). Exakte neue Paket-/Versions-/Signatur-/Downloadbelege, Vorversionsvergleich und Fold7-Installation bleiben ausständig. |
| 28 | Tatsächlich autonom weiterentwickeln, vorhandene hochwertige Arbeit nutzen, Eigentümermängel priorisieren, weitere Aufträge systematisch fortführen; nicht nach Bestandsaufnahme, Einzeltest, Zwischenbericht oder bloßer APK-Kompilierung für erledigt erklären. Fortschritte nachvollziehbar sichern. | Konkrete Implementierungen, Normalimporte, vollständiger I-01-Weg, Kampf-/Prologteilprüfungen und verbindliche Belegpfade sind gesichert. Die beiden roten Kohortenbefunde wurden gezielt bearbeitet; der Status der gemeinsamen Wiederholung steht oben. Die nächsten Produktions- und Qualitätsarbeiten sind im [Integrationsbericht][next] geführt. Der vollständige 28-Abschnitte-Auftrag bleibt aktiv. |

## Nächste gemeinsame Integrationsschritte

1. Die vollständige unveränderte Originalpromptkopie referenzierbar sichern und
   dieses weiterhin vorläufige Register gegen eventuell fehlende Einzelbedingungen
   abgleichen. Die vorhandene Extraktion wird nicht als vollständiger Wortlaut ausgegeben.
2. Den bestandenen 42er-Abschluss samt gebundener Revision und Ressourcen als
   Integrationsbasis verwenden. Der spätere kanonische Produktionslauf muss
   seine eigenen neu materialisierten Eingänge und seinen aktuellen Commit
   erneut durch die verbindlichen Gates führen; die Originalrotlogs bleiben erhalten.
3. Die vollständige Motion-Qualitätsprüfung sowie echte I-01-/Wasser-, Figuren-,
   Kampf- und Prologaufnahmen auf dem gemeinsamen Stand ausführen, sobald ein
   tatsächlich verfügbarer grafischer Bauort vorhanden ist. Capture und
   Übertragung sind implementiert; `captured_unreviewed` ersetzt keine Sichtprüfung.
4. Nach verfügbarem autorisiertem Projektzugang den neuen Controllerstand regulär
   anbinden und denselben geprüften Kandidaten durch den vorgesehenen Produktionsweg
   führen. Die dokumentierte GitLab-Kontoblockade und der lokale Xvfb-Socketfehler
   werden nicht durch Ersatzkonten oder weitere lokale Transportversuche umgangen.
5. Erst nach den verbindlichen Gates den neuen QA-APK-Export, eingebettete Quellen
   und Originalressourcen, ARM64, Signatur sowie vollständigen unabhängigen
   Rückdownload prüfen. Fold7-Installation, Bedienung, sichtbare Bewegungsqualität
   und Geräteleistung bleiben zusätzliche tatsächliche Abnahmen.

Der [aktuelle Integrationsbericht][next] und die zugeordneten Originalbelege
führen den nächsten Status fort. Dieses Register erklärt weiterhin keinen
Gesamtabschnitt des Masterauftrags für vollständig erledigt.

## Zugeordnete aktuelle Quellen

Alle Links verweisen auf vorhandene Repositorydokumente oder Originalbelege.
Frühere Zahlen vom 30.11.2026 bleiben in ihren historischen Paketen erhalten;
sie werden nicht mit den heutigen Läufen zu einer vermeintlichen Gesamtfreigabe
addiert. Die Schlussläufe vom 01.12.2026 binden jeweils ihre tatsächlichen Quellen
und materialisierten Eingänge. Auch gleiche Git-Trees ersetzen diesen zusätzlichen
Ressourcenbeleg nicht.

[source]: evidence/evolution_recovery_20261201/tested-source-identity.json
[next]: EVOLUTION_NEXT_STEPS_20261201.md
[camera]: evidence/i01_camera_water_20261201/README.md
[cohort]: evidence/evolution_recovery_20261201/first-42/summary.json
[action]: ACTION_WORLD_PHASE_20261201.md
[pending]: YOUTH_COMBAT_PENDING_20261201.md
[city-build]: evidence/evolution_recovery_20261201/city-original-rebuild/final-build-receipt.json
[city-routes]: evidence/evolution_recovery_20261201/city-original-rebuild/native/qa_city_routes.json
[workplaces]: evidence/evolution_recovery_20261201/city-original-rebuild/native/authored_workplaces.json
[weather]: evidence/evolution_recovery_20261201/first-42/i00-weather.json
[director]: evidence/evolution_recovery_20261201/first-42/opening_director.log
[transfer]: CAPTURE_TRANSFER_20261201.md
[build]: BUILD_CAPABILITY_20261201.md
