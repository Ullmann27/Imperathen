# Arbeitsauftrag für Agenten – IMPERATHEN

## APK nur vollständig, Hände an jeder Figur – Anweisungen von Heinz, 03.12.2026

- **Eine APK wird erst gebaut, wenn ausnahmslos alles eingearbeitet ist, was Heinz verlangt hat.** Keine Zwischen-APK,
  keine Teil-APK, kein „Stand zum Ansehen“. Solange ein Pflichtpunkt offen ist, wird der Punkt benannt und
  weitergearbeitet, nicht gebaut. Der Stand je Kriterium steht in
  [docs/44_integration/APK_ABNAHME_MATRIX_20261203.md](docs/44_integration/APK_ABNAHME_MATRIX_20261203.md).
- **Finger, Handgelenke und Handdrehung passen bei jeder Figur zur Körperhaltung, ausnahmslos; bei Tieren ebenso
  Pfoten und Hufe.** Keine Figur kommt ohne `hand_posture_test` und ohne Nahaufnahme jeder Hand im echten Renderer ins
  Spiel. Verfahren und Grenzen:
  [docs/44_integration/VALDORA_HAENDE_BEWOHNER_GESPRAECHE_20261203.md](docs/44_integration/VALDORA_HAENDE_BEWOHNER_GESPRAECHE_20261203.md).

## GitHub und GitLab: derselbe Stand auf beiden – Anweisung von Heinz, 03.12.2026

Heinz hat am 03.12.2026 zuerst angewiesen, alles nach GitLab zu übertragen und dort zu arbeiten, und dies am selben Tag
berichtigt. Es gilt die spätere Fassung:

- **Kein Unterschied zwischen GitHub und GitLab.** Jeder Commit des Arbeitszweigs geht mit demselben Hash auf beide
  Plattformen (`origin` = GitHub, `gitlab` = GitLab). Keine Plattform führt.
- **Die nächste APK wird dort gebaut, wo der Bau gerade funktioniert.** Die Wahl trifft, wer baut, und nennt sie mit
  Nachweis. Stand 03.12.2026: GitLab-Pipelines scheitern an erschöpften Rechenminuten (`ci_quota_exceeded`); GitHub
  Actions laufen.
- Keine liegengebliebenen Zweige: Neues wird in den Arbeitszweig eingebaut, angeschlossen und geprüft, nicht daneben
  abgelegt.
- Unverändert gelten: kein Force-Push, kein Push auf `main`, kein Überschreiben auseinandergelaufener Zweige, keine
  gesenkte Prüfschranke, keine Freigabe ohne Geräteabnahme, keine Käufe.
- **Beide Projekte sind öffentlich**, auf GitLab auch die Paketablage. Private Figuren, Rohmodelle und Renderbilder
  privater Modelle gehören in keines der beiden. Sie sind im privaten GitLab-Projekt
  `Ullmann27/imperathen-figuren-privat` gesichert (Laufzeitdateien, Originale, Bestellnachweise).
- GitLab-Pipelines starten nach `.gitlab-ci.yml` nur für Merge Requests und wenige benannte Zweigmuster. Reine
  Übertragungen mit `git push -o ci.skip` ausführen.

Stand und Nachweis der Übertragung: [GITLAB_TRANSFER_20261203.md](docs/44_integration/GITLAB_TRANSFER_20261203.md).

## Werkzeugvorgabe für Figuren, Animation und Film – Heinz, 02.12.2026

Bei beauftragter Figuren-, Bewegungs-, Sprach- und Filmszenenproduktion die vorhandenen
Werkzeuge selbständig einsetzen. Meshy für individuelle 3D-Quellen und Texturen
nutzen, Runway für Filmaufnahmen und visuelle Bewegungsreferenzen. Vorhandene
Originale im Konto und im Projekt zuerst wiederverwenden. Vorhandene Abonnements
nutzen, nichts kaufen oder buchen und keine zusätzlichen Kosten verursachen.

Heinz genehmigt den Upload von IMPERATHEN-Figuren und Animationsdateien an die für diesen Auftrag ausgewählten Animationsdienste. Bei Higgsfield das ausdrücklich genannte Basic-Konto nutzen, Kosten vorab prüfen und einen gezielten Entwurf prüfen, bevor weitere Credits eingesetzt werden.

Zwischen Runway-Film, 3D-Modell, importierter Skelettanimation und spielbarer
Szene strikt unterscheiden. Godot zeigt und prüft das tatsächliche Modell und die
Bewegung. Rokoko-Originalexporte nur als echte Skelettdateien zählen. Kein
Ersatz durch Standbilder, Videopixel oder umbenannte Dateien.

Sextus, Vibius und der junge Hauptcharakter geben die visuelle Messlatte vor.
Benannte Figuren, insbesondere Caesar und Brutus, brauchen eigene Gesichter,
Proportionen, zeitgerechte Kleidung, Rollengestik und eine eigene Stimme. Keine
generischen umgefärbten Doppelrollen. Aussehen unter gleichen Bildbedingungen
vergleichen. Gehen mit belastetem Standfuß, Laufen, Bremsen, Drehen, Greifen,
passende Spielkampfanimationen sowie Sprechen mit Stimme und Lippenbewegung
getrennt am echten Modell abnehmen. Figurenquellen, Missions-IDs und Spielstände
erhalten. Kein Ersatz der freigegebenen Modelle und kein Main-Merge.

## Abgelehnte Figurendarstellung – Heinz, 02.12.2026

Heinz lehnt alle generischen Erwachsenen als sichtbare Darsteller ab. Das gilt
für Eltern, Dorfbewohner, Handwerker, Stadtbevölkerung, Truppen und historische
Figuren, einschließlich Galerie, Distanzmodellen und Ladefehlern. Sextus und
Vibius behalten ihre eigenen geprüften Originale. Unbesetzte Interaktionen
werden für die Produktion zurückgestellt. Vorhandene Spielstände bleiben lesbar.

Caesar darf im Prolog, in der Figurengalerie und in weiteren Spielansichten
ausschließlich mit seiner eigenen realistischen Figur dargestellt werden.
Das bisher verwendete generische Offiziersmodell ist als Caesar verworfen.
Bis ein geeigneter Darsteller vorliegt, kann seine Originalstimme über
einer Einstellung des Lagers oder der zuhörenden Legion zu hören sein.
Für bereits verworfene Darsteller keine weiteren Varianten oder
Animationsvorschauen rendern und kein Generierungskontingent verwenden.

## Plattformübergreifende Produktion und fünf aktuelle APKs – jüngster Auftrag 30.11.2026

Verbindlich gilt [CLOUD_ANDROID_PRODUCTION.md](docs/engineering/CLOUD_ANDROID_PRODUCTION.md)
ergänzend zu den erhaltenen Standards. Dieser Auftrag betrifft ausschließlich
IMPERATHEN. GitHub führt; GitLab prüft unabhängig; die lokale ChatGPT-/Codex-Linuxumgebung
und ein eindeutig diesem Projekt zugeordneter Render-Dienst sind zusätzliche Bauorte,
soweit tatsächlich verfügbar und ohne unfreigegebene Kosten. Quellen, Originalressourcen,
Spielstände, Produktionssignatur und parallele Arbeiten erhalten.

Der neueste ausdrückliche Nutzerauftrag erlaubt bei belegten offenen Pflichtnachweisen
einen klar gekennzeichneten Testkandidaten mit separater QA-Paketkennung. Das präzisiert
die ältere Regel gegen Zwischenlieferungen unten: keine Behauptung einer Gesamtfreigabe,
kein automatischer Ersatz eines roten Releasebaus und keine abgeschwächten Tests.
Die unveränderten Fehlerbefunde und noch offenen Geräteprüfungen werden mitgeliefert.

Höchstens fünf erfolgreich geprüfte und tatsächlich abrufbare IMPERATHEN-APKs aufbewahren.
Erst nach vollständiger Speicherung und Byte-Readback der sechsten darf die älteste
verwaltete APK entfernt werden. Fehlerhafte neue Bauten verdrängen keine brauchbare
Version. Kleine Herkunftsnachweise erhalten. Keine Löschung von Quellzweigen, Assets,
Signierschlüsseln, fremden Projekten oder ungeprüft zugeordneten Dateien.

### Gemeinsamer Vertrag und getrennte Freigabestufen

Der GitHub-Release-Publisher verwaltet vollständig freigegebene Produktions-APKs mit ihrer vorhandenen Signaturidentität. Der zusätzliche GitLab-Paket-Publisher dient ausschließlich ausdrücklich gekennzeichneten QA-Testkandidaten mit eigener Paketkennung. Er ersetzt keine fehlende Gesamtfreigabe. Beide Wege müssen vollständige Downloadbytes prüfen und denselben Aufbewahrungsgrundsatz beachten. Fünf Dateien je Speicherort sind kein Beleg für insgesamt fünf Dateien. Solange historische Downloads nicht vollständig zugeordnet und die Speicherorte nicht gemeinsam inventarisiert sind, bleibt `global_storage_limit_verified` falsch. Die lokale Ablage ist ein optionaler, vorübergehender Arbeitsbereich; bei flüchtiger Umgebung ist ein tatsächlicher Cloud-Build mit dokumentierter Herkunft zulässig.

## APK-Bau und fünf aufbewahrte Fassungen – 30.11.2026

Heinz beauftragt den APK-Bau in der verfügbaren ChatGPT-Ausführungsumgebung und eine rollierende Aufbewahrung von fünf erfolgreich geprüften APK-Fassungen. GitHub bleibt die führende Quelle und der zentrale Downloadbestand; GitLab bleibt unabhängige Prüfplattform. Die Regel bedeutet Wiederholung nach einer neuen erfolgreichen Veröffentlichung, keinen dauernden zeitgesteuerten Neubau.

`config/apk-retention.json`, `tools/apk_retention.py` und der Anschluss in `tools/publish_village_download.py` setzen die Aufbewahrung um. Erst bestehende vollständige Freigaben prüfen, die konkrete APK samt gebundenen Berichten hochladen, die tatsächlichen APK-Bytes vollständig zurücklesen und ihre Größe sowie SHA256 bestätigen. Erst danach darf die älteste ausdrücklich verwaltete APK verschwinden, wenn fünf streng neuere bestätigte Fassungen erhalten bleiben. Ein fehlgeschlagener Versuch verdrängt keine gute Fassung. Während Übertragung und Wiederaufnahme darf der Bestand vorübergehend größer sein; erst erfolgreiche Bereinigung gilt als abgeschlossene Fünfer-Aufbewahrung.

Nur die konkrete verwaltete APK-Asset-ID löschen. Quellhistorie, Originalassets, Release-/Versionsmetadaten, Abnahmebelege, Schlüssel und Spielstände bleiben erhalten. Bereits ausgemusterte APKs bei Wiederholungen nicht erneut hochladen und keine ausgemusterte Version als aktuellen Download melden. Historische unverwaltete Dateien zuerst inventarisieren; keine automatische Übernahme allein nach Namen oder API-Prüfsummen und keine globale Fünfer-Garantie behaupten, solange dieser Altbestand fortbesteht. Der vorhandene Signatur- und Dual-Plattform-Standard gilt unverändert. Temporäre Bauordner sind kein dauerhafter Downloadspeicher.

Nachweis und tatsächliche Grenzen: [CHATGPT_APK_RETENTION_20261130.md](docs/44_integration/CHATGPT_APK_RETENTION_20261130.md). Ein Test dieses Werkzeugs ist keine Spiel-, Signatur-, Geräte- oder APK-Abnahme. Kein Main-Merge und kein kostenpflichtiger Dauerbetrieb werden dadurch autorisiert.

## Verbindliche Plattformführung und Abnahme – 30.11.2026

GitHub ist das führende Entwicklungsrepository; GitLab prüft den identischen Commit und sämtliche erforderlichen Eingänge in einer frischen zweiten Umgebung. Vor jeder Änderung [den verbindlichen Entwicklungsstandard](docs/engineering/GITHUB_GITLAB_STANDARD.md) und [den aktuellen Synchronisierungsnachweis](docs/44_integration/GITHUB_GITLAB_CONVERGENCE_20261130.md) lesen. Bestätigte GitLab-Reparaturen per nachvollziehbarem GitHub-PR zurückführen, danach denselben Stand auf beiden Plattformen prüfen. Keine getrennten Hauptentwicklungsstände, kein Force-Push, keine Löschung wertvoller Zweige, keine Überschreibung paralleler Arbeit, keine eigenmächtigen Rechte-/Tarifänderungen. Produktfehler, Infrastrukturprobleme und Berechtigungsfehler getrennt belegen. Quellmetadaten, ein erfolgreicher Bau oder alte Artefakte ersetzen keine vollständige Funktions-, Ressourcen-, Signatur- und Geräteabnahme. Kostenpflichtige Dienste benötigen eine gesonderte Freigabe. Bestehende Motion-/Asset-/Audio-/APK-Gates bleiben unverändert streng.

## Verbindlicher GitHub-/GitLab-Qualitätsstandard – 30.11.2026

Auf ausdrücklichen Auftrag von Heinz gilt ab jetzt für jede beauftragte Entwicklung der in [docs/DUAL_PLATFORM_RELEASE_STANDARD.md](docs/DUAL_PLATFORM_RELEASE_STANDARD.md) beschriebene Ablauf.

- GitHub ist die führende Quelle. Bestätigte GitLab-Reparaturen werden nach GitHub zurückgeführt; GitLab ist eine zusätzliche unabhängige Prüf- und Buildumgebung.
- Vor Integration alle relevanten Zweige, exakte Commits, Originalressourcen und Abhängigkeiten vergleichen und sichern. Keine bestehenden Repositories, Zweige, Assets oder Reparaturen ohne vollständigen Inhalts- und Abhängigkeitsnachweis löschen oder überschreiben. Kein Force-Push.
- Den vollständigen gemeinsamen Quellstand zuerst auf GitHub prüfen, danach **denselben Git-Commit und denselben Tree** unverändert nach GitLab übertragen und dort mit frischem Checkout, neuem Import und denselben verbindlichen Prüffällen erneut prüfen. Gleicher Dateibaum bei verschiedenen Commit-IDs ist eine Inhaltsgleichheit, kein Nachweis identischer Commit-Provenienz.
- Produktfehler, Unterschiede der Buildbedingungen, zusätzliche GitLab-Prüfbefunde und Infrastruktur-/Berechtigungsfehler getrennt dokumentieren. Fehlender Runner, fehlende Berechtigungen, übersprungene Gates oder Billingblockaden ergeben niemals eine Freigabe.
- Jede Reparatur verändert den Kandidaten. Danach die betroffenen Nachweise erneuern und die vollständige finale Abnahme auf der gemeinsamen neuen Revision durchführen. Keine Testgrenze senken, kein fehlerhaftes Gate löschen.
- Vor APK-Auslieferung Quellcommit, Ressourcen, eingebetteten nativen Pin/PCK, Versionsidentität, SHA-256 und tatsächliche Signatur prüfen. Alte APKs nicht umbenennen oder als neue Integration ausgeben.
- Bestehende Spiel-, Daten-, Besitzer-, Signatur-, Kosten- und Main-Schutzregeln gelten weiter. Dieser Zusatz autorisiert keine Schlüsselausgabe, keinen Kontenwechsel, keine Installation und keinen Main-Merge.
- Der Status der technischen Verankerung und der Status einer konkreten Produktabnahme sind verschieden. Ein gespeicherter Standard oder ein bestandener Vertragstest bedeutet keine bestandene Spiel-, PCK-, APK- oder Geräteprüfung.


### Ausführbare Ergänzung des Quellvergleichs

`tools/ci/source_identity.mjs` und [die technische Anleitung](docs/00_governance/DUAL_PLATFORM_SOURCE_IDENTITY.md)
prüfen Commit, Tree und tatsächliche versionierte Dateibytes einschließlich LFS-Nutzdaten.
Der kleine GitHub-Workflow führt diese Prüfung aus; `.gitlab/ci/source-standard.yml` ist der
lokale Zusatz für die erhaltene GitLab-Rootkonfiguration. Die GitLab-Migration und deren
bestehende Buildjobs werden nicht ersetzt. Diese Quellbelege ergänzen den gemeinsamen
`game.dual-ci-provenance/v1`-Vertrag; sie sind selbst keine Produkt- oder Releasefreigabe.

## Asset-First-Produktionsstandard – 29.11.2026

Für neue Assets gilt [die Produktionsbibel](docs/44_integration/ASSET_FIRST_PRODUCTION_BIBLE.md) mit [Render-Mastertemplate](docs/44_integration/ASSET_RENDER_MASTER_TEMPLATE.md) und [Charakter-Nachfolge](docs/44_integration/CHARACTER_LIVELINESS_NEXT.md). Vorhandene platzierte Gebäude, Runtime- und Save-Autoritäten bleiben erhalten. Die Standardwerte sind Prüfziele, keine ungetesteten Freigaben. Der [Asset-DEV_LOG](docs/44_integration/ASSET_FIRST_DEV_LOG.md) hält Nachweise und Blocker fest.

## Verbindlicher CharacterCore-Standard – 28.11.2026 (Auftraggeber)

Vor jeder Figuren-, Meshy-, Blender-, Rigging-, Animations- oder Ausrüstungsänderung die AETERNA CharacterCore-Grundlage und ihre aktuellen Nachfolger prüfen. Referenz: feature/aeterna-character-foundation-integration-20261128, Commit db3153cb401963e7e54f1665b00a3efebb6358d9, docs/44_integration/CHARACTER_CORE_PHASE1.md; zusätzlich die aktuelle Equipment-Phase und gemeinsame Integrationsrevision prüfen. Keine konkurrierende Bewegungsautorität oder parallele Animationsarchitektur einführen. Originalmeshes erhalten; Rigadapter, Bone-Namen, AnimationTree, Terrain-IK, Blicksteuerung und Ausrüstungsschnittstellen an den gemeinsamen Vertrag anbinden. Vor Laufzeitfreigabe pro Modellfamilie tatsächlichen Godot-Import, CharacterCore-Bindung, Bewegung, Bodenkontakt, Deformation, LOD und Ausrüstung nachweisen. Statische Review-GLBs sind keine integrierten NPCs. Bestehende Spielautorität und Qualitätsgates nicht umgehen. Alle Agenten müssen diese Regel vor Änderungen lesen; die vollständige Integration ist auf einer gemeinsamen Revision nachzuweisen.


## Verbindliche Lieferregel: gemeinsamer Stand Null (26.11.2026)

Der Auftraggeber verlangt die vollständige Integration der jeweils bereits entwickelten Neuerungen und selbstständige Reparatur aller fehlgeschlagenen Prüfungen. Keine alten APKs, Zwischen-Builds, isolierten Teilstände, Screenshots oder Arbeitspläne als Ersatz für die beauftragte Lieferung ausgeben. Alle parallelen Entwicklungen gegen einen gemeinsamen Quellstand abgleichen, Konflikte und fehlende Laufzeitanschlüsse beheben, CI-Fehler bis zur Ursache verfolgen und die vollständige Regression, Motion-/Sprach-/Asset-Gates, APK-Inhaltsprüfung und Signatur auf derselben Quellrevision erneut ausführen. Tests nicht löschen, umgehen oder Qualitätsgrenzen absenken. Noch nicht integrierte Änderungen oder fehlende Prüfnachweise blockieren die Gesamtauslieferung. Interne CI-Prüfpakete sind keine Nutzerlieferung. Erst nach belegter Gesamtfreigabe den aktuellen APK-Link samt knappen Nachweisen ausgeben; bei einer technisch nicht abschließbaren Aufgabe knapp und wahrheitsgemäß den Blocker benennen, ohne eine Zwischen-APK als Ergebnis anzubieten. Bestehende Grenzen zu main, Signierschlüsseln, Kosten und Geräteabnahme bleiben unverändert.

## Präzisierung der Game Direction – 26.11.2026

Verbindlich ergänzend zum Masterhandbuch 3.0 (Wortlaut und Folgen: [docs/00_governance/GAME_DIRECTION_2026-11-26.md](docs/00_governance/GAME_DIRECTION_2026-11-26.md), Entscheidungen D-015 bis D-022):

- Kampagnenbeginn 58 v. Chr. in Valdora bei Aquileia, Held zwölf Jahre; die Welt verändert sich über Jahrzehnte (keine statische historische Welt).
- Kein binäres Freund-/Rivale-Flag als Grundlage; Marcus und schrittweise alle wichtigen NPCs mit Erinnerungen, Beziehungen, Interessen, eigenen Entscheidungen und Alterung.
- Regulärer Start ohne Geld, Waffen oder Rüstung; 30 Denare nur in gekennzeichneten Test-/Entwicklungsszenarien; bestehende Saves unbeschädigt.
- Drehbuchfiguren bleiben; Nerva, Livia und Priscilla werden eigenständige Bewohner statt Doppelrollen.
- Germanische Gruppen als eigenständige Zivilisationen, nicht automatisch Feinde.
- Überfälle aus dem Fraktionssystem mit Ursachen und Folgen; I-10 bleibt geschützt; keine endlosen Überfallserien.
- Ein autoritativer Weltzustand für Strategie, Open World und Missionen; die Welt entwickelt sich auch ohne den Spieler.
- Zielbilder als Orientierung; keine künstliche Größenbegrenzung, aber Paket- und Streaming-Architektur; kostenpflichtige Dienste (z. B. Meshy) erst nach Freigabe von Umfang und Kosten; Fable 5.2 erst nach gesonderter Zwischenabnahme; kein Merge nach `main`.
- Ergänzt (D-023 bis D-030, [Wortlaut](docs/00_governance/GAME_DIRECTION_2026-11-26_B.md)): Talgefecht als Prüfstand 58 v. Chr. Rom gegen eine eigenständige germanische Gruppe, Kind ohne Befehlsgewalt; Axt und Schild nur seltene rekonstruierte Variante, weitere Kriegerfamilien, keine umgefärbten Römer; Militärweg freiwillig, Führung nur über Laufbahn; hybrides Kampfsystem in drei Ebenen, kein Schaden vor dem Trefferzeitpunkt, keine Duplikate beim Ebenenwechsel; Soldaten als Menschen mit Lebenslauf; Bände I–IV 58–27 v. Chr., Zeitarchitektur ohne Jahr null; Dynastie später, ohne P0/P1 zu verzögern.

## Präzisierung nach dem Spieltest – 23.11.2026

Heinz bewertet die bisherige APK als sehr frühe Rohfassung. Der neue Anfang soll einen Zwölfjährigen in einem **bereits bestehenden, funktionierenden Dorf** mit Eltern, Nachbarn, Markt und Handwerk zeigen. Der frühere sofortige Wiederaufbau und die erste selbst gebaute Hütte sind für diesen neuen Einstieg überholt. Beziehungen, sinnvolle verbundene Aufgaben, Schmiedelehre, beaufsichtigte Kontrollrunde und vorübergehende Wachhilfe gehen dem überraschenden nächtlichen Überfall voraus. Kein automatischer kurzer Sprung vom Kind zum Erwachsenen, Soldaten oder Kaiser.

Weitere ausdrückliche Ziele sind natürliche Arm- und Körperbewegungen, normales Gehtempo und getrenntes Laufen, erlernbare unbewaffnete Techniken, später ausrüstungsgebundener Schwert-/Schildkampf, ein größeres bewohntes Dorf, nutzbare Innenräume ohne Boden- oder Personendurchdringung, eine Zielkarte und größere Touchflächen. Konsolenqualität bleibt ein Ziel; Entlastung und Wärmeverhalten des Handys müssen gemessen werden. Die vorhandenen Befugnisse und Grenzen für Entwicklung, Android-Prüfbau, isolierte Branches und Draft-PRs bestehen weiter.

Der aktuelle Arbeitszweig heißt `feature/childhood-village-20261123`. Vor Änderungen [die tatsächliche Übergabe](docs/18_childhood/HANDOFF.md) lesen. Der neue Abschnitt wird nur für ausdrücklich neue römische Kindheitsspiele aktiviert; alte Saves behalten ihren bisherigen Weg. Die zwei gewünschten Folgechat-Prompts liegen unter `docs/18_childhood/CHAT_A_BEWEGUNG_KAMPF_STEUERUNG.md` und `CHAT_B_DORF_GESCHICHTE_WELT.md`, jeweils mit drei Arbeitsagenten. Den Remote-Stand prüfen und fremde Änderungen erhalten.

## Aktueller Entwicklungsauftrag – 22.11.2026

### Erweiterung vom 23.11.2026: gelebtes Dorf und offene Römerwelt

Heinz beauftragt drei Agenten, den Anfang mit Handlung, Gesprächen und tatsächlicher Spielmechanik auszubauen. Zunächst regiert ein anderer. Der Spieler hilft beim Wiederaufbau, lernt Menschen und Berufe kennen, lebt im Dorf, verteidigt es und entwickelt Fähigkeiten durch seine Handlungen. Reale Einwohner besetzen Arbeitsplätze und fehlen dort, wenn sie verteidigen oder zur Truppe wechseln. Die langfristige Richtung ist eine offene Römerwelt mit historisch belegter Ausgangslage und durch Spielerhandlungen abweichenden Verläufen. Der Kampagnenbeginn ist 58 v. Chr. in Valdora bei Aquileia (Vorgabe D-015 vom 26.11.2026; ersetzt das frühere Startjahr um 100 n. Chr.); lokale Fiktion, belegte Ereignisse und alternative Geschichte sind ausdrücklich zu unterscheiden.

Der integrierte Entwicklungsstand und die tatsächlichen Grenzen stehen in `docs/17_village_life/PLAYER_VISION.md`, `ECONOMY.md`, `STORY.md` und `ASSETS_AND_WORLD.md`. 32 × 32 km sind eine eigene technische Geländeplanung, keine verifizierte GTA-VI-Fläche und keine Behauptung einer fertig bevölkerten Welt. Android bleibt erstes Ziel; ein PS5-/AAA-Niveau ist das Gestaltungsziel, kein bereits belegtes Ergebnis. Die bisherigen Befugnisse für isolierte Implementierung, Tests, Android-Prüfbau und Draft-PR gelten weiter.

Der neueste ausdrückliche Nutzerauftrag lautet: mit drei Agenten das Spiel so weit wie möglich aufbauen; ein späterer Durchgang mit Sol 6.2 oder Astra 6.2 folgt separat. Damit ist die frühere Programmierpause für diesen Entwicklungsblock aufgehoben. Erlaubt sind eigener Spielcode, lokale Engine- und Blenderarbeit, Tests sowie ein isolierter Entwicklungsbranch und Draft-PR. Das Repository bleibt öffentlich. Keine neuen kostenpflichtigen Dienste beauftragen, keinen eigenmächtigen Modell-/Tarifwechsel vornehmen und nicht ohne passenden Auftrag nach main mergen.

Für einen ersten ausführbaren 3D-Prototypen wird die vorhandene Godot-Installation genutzt. Dies entscheidet nicht die endgültige Produktionsengine. Die Pipeline und Dateizuständigkeiten stehen in docs/10_development/AGENT_PIPELINE.md.

### Nachfolgende Android-Korrektur

Der Nutzer hat anschließend ausdrücklich klargestellt: „Nein, es soll einmal auf Android laufen.“ Der aktuelle Lieferauftrag ist deshalb eine tatsächlich gebaute, installierbare Android-APK des vorhandenen Prototyps. Android-Bau, APK-Prüfung, passende mobile Korrekturen, Ausführung auf einem verfügbaren Android-Emulator und Bereitstellung des Prüfbau-Artefakts sind Teil dieses Auftrags. PC ist nur Entwicklungsumgebung beziehungsweise spätere Erweiterung. Kein Store-Release und kein Merge nach main. Private Signierschlüssel bleiben außerhalb des öffentlichen Repositorys; nur verschlüsselte Sicherungen dürfen als Bauartefakt gespeichert werden.

## Historischer Vorbereitungsauftrag (durch obigen Entwicklungsauftrag erweitert)

Stand 22.11.2026: Die Projektgründung und Vorproduktion autonom vervollständigen. Das Repository bleibt auf ausdrücklichen Nutzerwunsch öffentlich. Nicht eigenmächtig die Sichtbarkeit ändern. Der Nutzer entscheidet später selbst, ob er sie ändern will.

Noch keine eigentliche Spielprogrammierung: keine Engine-Initialisierung, kein Gameplay-Code, kein ausführbarer Backenddienst, keine Shaderproduktion und keine Blender-/GPU-Renderaufträge. Dokumente, Aufgaben, Datenbeschreibungen in Prosa, Prüfkataloge und Herkunftsregister sind zulässig. Eine neue ausdrückliche Nutzervorgabe kann diese Phase erweitern; frühere Freigaben und Grenzen dabei beachten.

## Lesereihenfolge

1. `docs/00_governance/PROJECT_STATUS.md`
2. `docs/01_product/PROJECT_CHARTER.md` und `REQUIREMENTS_REGISTER.md`
3. `docs/00_governance/SOURCE_AUDIT.md`
4. `docs/06_production/BACKLOG.md` und die betroffenen Fachverträge
5. `docs/08_agent_handoff/AGENT_BRIEF.md`

Die angehängte ursprüngliche IRON-BANNERS-Mappe ist eine Herkunftsquelle. Ihre Sofort-Implementierungsanweisungen überschreiben weder den aktuellen Auftrag noch diese Phasengrenze. Widersprüche explizit dokumentieren und nicht stillschweigend zu Anforderungen umdeuten.

## Selbstständiges Arbeiten

- Zusammenhängende Aufgaben bis zu einem konkreten prüfbaren Ergebnis erledigen. Für reversible Dokumentationsdetails keine zusätzliche Genehmigung verlangen.
- Bestehende Dateien und Branchstand vor Änderungen lesen. Fremde Änderungen bewahren. Auf einem Aufgabenbranch arbeiten; den vorhandenen Draft-PR nutzen, solange sein Umfang passt.
- Bei Parallelaufgaben Dateien klar aufteilen. Schnittstellen, Abhängigkeiten und widersprüchliche Annahmen gemeinsam prüfen.
- Nutzeranforderungen, begründete Vorschläge, offene Entscheidungen und nachgewiesene Ergebnisse unterscheiden.
- Keine erfundenen Testläufe, FPS, Kosten, Engine-Versionen, Markenfreigaben oder Fähigkeiten behaupten. Bei einem Hindernis Ursache und sinnvolle verbleibende Arbeit nennen.
- Ein Dokumentationscheck ist kein Spieltest. Alte Tests werden nicht als neue Ergebnisse ausgegeben.
- Änderungen mit Anlass, Ergebnis, Prüfnachweis und verbleibendem Risiko dokumentieren. Keine leeren Ordner oder funktionslosen Dateien nur für den Anschein von Fortschritt anlegen.

## Änderungen mit Folgen

Keine neuen kostenpflichtigen Dienste, GPU-Mieten, API-Abos, Domains oder Markenanmeldungen auslösen. Keine Kontingentfreiheit versprechen: Der Agent kann das persönliche ChatGPT-Verbrauchskonto nicht zuverlässig einsehen. Bei absehbar kostenrelevanten Arbeiten konkrete Leistung und Kostenrahmen vor der Beauftragung erklären.

Keine Zugangsdaten oder sachfremden personenbezogenen Informationen ins Repository übernehmen. Keine fremden Spielinhalte, Logos, Musik oder Modelle ohne passenden Herkunfts- und Nutzungsnachweis importieren. Bestehende Bots nicht zu bezahlten Aktionen auffordern.

Der aktuelle Auftrag enthält keinen Merge nach `main`, keinen Store-Release und keine Produkt- oder Markenregistrierung. Die oben beauftragte Android-Prüf-APK darf geliefert werden. Weitere Veröffentlichungen benötigen einen passenden Auftrag; bereits erteilte Befugnisse nicht erneut erfragen.

## Übergabe

Zum Abschluss konkrete Dateien, Issue-Nummern, Branch und Commit nennen, tatsächlich überprüfte Ergebnisse von geplanten Arbeiten trennen und den nächsten ausführbaren Schritt beschreiben. Den Spielerfolg und die gewünschte offene Karriereentwicklung bewahren; keine automatische Kaiserkarriere und kein versteckter Ersatz der Stadtbausimulation durch reine Menüverwaltung.


## Architektur- und GitHub-Regeln – 28.11.2026 (verbindliche Ergänzung)

- Vor jeder Aufgabe die **tatsächliche Zielrevision** bestimmen und deren `AGENTS.md` sowie `ARCHITEKTUR_INDEX.md` lesen. Nicht von der historisch leeren `main` ausgehen. Bestehende Leases und die aktuelle gemeinsame Integrationslinie prüfen.
- Pro Durchlauf genau eine zusammenhängende Phase oder ein Issue. Eigenen `feature/<modulname>`-Branch vom passenden geprüften Stand erstellen, bei Korrekturen einen isolierten Fix-Branch nutzen. Kein direkter Commit oder Merge nach `main`; bestehende Freigabe- und Kostengrenzen gelten weiter.
- Neuer GDScript-Code muss statisch typisiert und vollständig implementiert sein. Keine funktionslosen Methoden oder Platzhalter. Native `SkeletonModifier3D`-, `TwoBoneIK3D`- und `LookAtModifier3D`-APIs verwenden, wenn das Feature sie benötigt; keine neuen `SkeletonIK3D`-Abhängigkeiten. Native TwoBoneIK3D-Features benötigen Godot 4.6+; der aktuelle Prüfbuild verwendet Godot 4.7.2. Keine ungeprüfte 4.4-Kompatibilität versprechen.
- Keine `.uid`-Dateien manuell erzeugen, ändern oder löschen und keinen `.godot/`-Cache versionieren oder manipulieren. Bestehende Referenzen bewahren; enginegenerierte Cache-Dateien sind kein Quellcode.
- Der Root-Index ist eine **deterministische Inventur des jeweiligen Branches**: globale und innere Klassendeklarationen, Basistypen, Signale, öffentliche Methoden (ohne führenden Unterstrich) der tatsächlich vorhandenen Runtime-Skripte unter `prototype/scripts/` außer dem Testverzeichnis sowie Autoloads aus `prototype/project.godot`. Altcode wird wortgetreu erfasst; der Index ist kein Godot-Compiler und kein Nachweis vollständiger Typisierung.
- **Vor jedem Pull Request** neue/entfernte Runtime-Dateien im Git-Index erfassen und den Root-Index regenerieren, dann Generator-Test und Aktualitätsprüfung ausführen:
  ```sh
  node tools/architecture/build_index.mjs
  node tools/architecture/test_index.mjs
  node tools/architecture/build_index.mjs --check
  git add ARCHITEKTUR_INDEX.md
  ```
  Anschließend den tatsächlich vorgesehenen Diff kontrollieren und mit dem Feature committen. Der read-only Workflow prüft relevante PRs, schreibt aber nicht ins Repository und führt keine Merges aus. Auf abweichenden älteren Branches zuerst die Foundation übernehmen, sobald freigegeben; keine fremden Änderungen überschreiben.
- Für jeden PR drei getrennte **simulierte Prüfschritte** dokumentieren: Godot Architect (Node-/Interface-Vertrag und Implementierung), Bug-Hunter/QA (Syntax-/Null-/Performance-/Indexprüfung und reproduzierbare Befunde), Lead Integrator (Korrektur, tatsächliche Tests, Git-Diff und Übergabe). Simulation ersetzt keine unabhängige Engine-Ausführung. Bei Setup ohne Runtime-Änderung ist das ausdrücklich festzuhalten.
- PR-Beschreibung: exakte Basis und Ergebnisrevision, betroffene Dateien/Nodes, öffentliche Schnittstellen, tatsächlich ausgeführte Prüfungen, offene Befunde und Freigabegrenzen. Kein angeblicher Testerfolg ohne Logbeleg.

### Phase 1 – bestehender Kandidat, kein Neustart

Die neue CharacterCore-Architektur wird bereits getrennt auf `feature/aeterna-character-core-phase1-20261128` ([Draft #208](https://github.com/Ullmann27/Imperathen/pull/208)) entwickelt. Schnittstellen und Szenen stehen dort in `docs/44_integration/CHARACTER_CORE_PHASE1.md`. Basis und Integration sind voneinander zu unterscheiden: Der Root-Index listet nur auf dem jeweiligen Branch vorhandene Klassen, nicht die geplanten Klassen der Phasen 1–13. Keine zweite konkurrierende CharacterCore-Klasse und kein paralleles Neuanlegen der vorhandenen Phase 1. Vor dem nächsten Feature den aktuellen Head, laufende Prüfungen und tatsächliche Abnahme prüfen; bestehendes WorldModel und Produktions-Assets bleiben autoritativ.

## APK-Produktion und direkte Auslieferung – 30.11.2026

Vor APK-, Download- oder Sicherungsaufgaben den [gemeinsamen Produktions- und
Auslieferungsstandard](docs/APK_PRODUCTION_AND_DELIVERY.md) und das
[konkrete Projektprofil](PROJECT_APK_PROFILE.md) lesen. Der dort dokumentierte
Ablauf gehört zur Projektgrundlage: vorhandenen geeigneten Bauweg und Signierer
verwenden, unveränderte Originalbytes prüfen, den direkten APK-Download vollständig
zurücklesen und Herkunft sowie unabhängige Sicherung nachvollziehbar festhalten.

Bauanbieter, Downloadanbieter, Archivierung und Geräte-/Produktabnahme getrennt
nachweisen. Eine Dateibereitstellung erklärt offene Entwicklungs- oder
Qualitätsaufträge nicht für abgeschlossen. Alle bisherigen Quell-, Ressourcen-,
Daten-, Signatur-, Kosten- und Branchschutzregeln bleiben erhalten. Dieser
Dokumentationszusatz startet keinen Build, ändert keine Kandidatenpins und
bewirkt keinen automatischen Merge oder eine automatische Handyinstallation.
