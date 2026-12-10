# GitHub-Zweiginventur und enger Inhaltsvergleich — 30.11.2026

## Fest gebundener Inventurstand

Die Inventur von **290 eindeutigen Entwicklungszweigen** bezieht sich auf
`refs/remotes/github/` um `2026-11-30T09:56:52.425537+00:00`.
`refs/remotes/origin/` ist nicht mitgezählt. Das Repository besitzt vollständige
Commit-Historie; der Blobfilter wurde für große Binärdaten beibehalten.

Vergleichsbasis: `d680784f82e721242ed079dd3d9e6c80c18232c1`,
Tree `7636b74a7599bb31361dd059a3da67d85e661f59`.

| Git-Abstammung der Branchspitze | Anzahl |
| --- | ---: |
| Bereits vollständig Vorfahr von d680 | 172 |
| Vor d680, ohne abweichende Basis | 7 |
| Abweichende Historie | 111 |

Die vollständige Namens-/Commit-/Tree-Tabelle liegt unter
`evidence/branch_inventory_20261130/github-branches.csv`; ihr SHA-256 ist
`20bed013ee83af76a6d75524f846b165b6be5e40e02309ca927c67948120876c`.
Die gezählten Referenzen blieben während der ursprünglichen Leseinventur gleich.
Spätere Recovery-Checkpoints sind dadurch nicht als damalige Branchspitzen
ausgegeben. Eine finale Plattform-Synchronisierung benötigt ihren eigenen
aktuellen Ref-Readback.

Eine abweichende Historie bedeutet nicht automatisch fehlende Produktinhalte.
Für die 118 nicht vollständig enthaltenen Spitzen wurden deren Änderungen
seit der jeweiligen Merge-Basis gegen den aktuellen Tree und dessen erreichbare
Objekt-IDs verglichen. Die maschinenlesbaren Summen sind **Beobachtungen über
mehrere Zweige**, keine Anzahl einzigartiger fehlender Dateien. Ein historisch
erhaltener Blob ist außerdem kein Beweis für semantisch aktuelle Integration.

## Der zusätzliche 290. Name ist aufgelöst

Gegen die tatsächlich erhaltene frühere API-Liste mit 289 eindeutigen Namen
existiert genau ein neuer Name:

`integration/github-gitlab-quality-local-apk-20261130`
bei `9d91f9d20a87213b051153daf7221f4961c13789`,
Tree `0c75cba118cf7fa5adf5de91d97e13522a41ebed`.

Seine 23 zusätzlichen Commits bestehen aus den fünf bereits bekannten
Recovery-Linien: `b9d796891260046212e60824b842b5c780692ee2`,
`edb0645666527a051dcd444ffeea600594fa1035`,
`96d0d4df77672dd650cd86484d6a970417503f36`,
`8c9198dd94a2fe91ae825987a6a7afd32b81161a` und
`aedf9eec9823a6acf975ba32d15e2effe4895b17`.

Alle geänderten Spiel-Runtime-/Assetpfade in diesem früheren Sammelcommit
entsprechen mindestens einem dieser Eltern. Die eigenständigen Auflösungen
betreffen CI-Trigger, AGENTS, den damaligen kanonischen Branchnamen, lokale
Cache-Retention und historische lokale Buildbelege. Der heutige Controller
bewahrt den neueren Registry-Upload, echten Job-Readback, Preflight und
gepinnten Java-Pfad; seine alte Version wird nicht wieder eingesetzt.
Die enge Cache-Auflösung ist in `LOCAL_CACHE_CONVERGENCE_20261130.md` erklärt.
Die historischen Bau-/Hostbelege bleiben ihrem damaligen Stand zugeordnet.

## Konkrete semantische Gegenprüfungen

Der zusätzliche kleine Quelltextvergleich umfasst 107 ausgewählte Dateipfade.
Er hat keine Engine, Modelle, Szenen oder produktiven Daten verändert.

| Älterer Zweig / Quelle | Tatsächlich beobachteter neuerer Inhalt |
| --- | --- |
| Neun Formation-/Kontakt-/Companion-/Jug-/Kamera-Reparaturzweige vom 27.–28.11. | Die hinzugefügten funktionalen Beiträge sind in d680 vorhanden. Die scheinbar fehlende Formation-Zeile ist mit der neueren `_body_step(..., _aggregate_step(...))`-Kollisionssteuerung umschlossen. |
| `feat/people-detail-realism-20261126`, `01af2fbd3a447d269a9e2f5b94f13a3c5b320e83` | Die alten Eye_L/Eye_R-Funktionen fehlen in `facial_motion.gd`, aber der aktuelle `head_gaze.gd`-Blob `0c08cd365c540b6f1b6f0235bdf5adbae998c877` steuert echte Augen-/Kopfknochen, Blickziele und Rig-Offsets und ist in VillagePerson angebunden. Daraus folgt **keine fehlende Blickfunktion**; parallele alte Knochensteuerung wäre eine unbewiesene Änderung. |
| `integration/imperathen-player-visible-recovery-20261126`, `614d846dec6682879776edf54b335568fb316259` | Die früheren privaten Haus-Footprinthelfer werden durch `HouseFamily.navigation_footprints(...)` ersetzt. Vegetations-Fan-Culling bleibt vorhanden und verwendet die neuere sichere Android-/Wetteranbindung. |
| `feature/city-detail-commerce-support-20261125`, `8315d7b27e635ab09653de4767451e11acb5a673` | Die ältere Marktoberfläche wurde durch konkrete römische HUD-/Icon-/Menükomponenten und zusätzliche Ablegen-/Handelsfunktionen erweitert. Eine Rücknahme auf den alten gesamten Blob würde diese neueren Beiträge verlieren. |
| `integration/imperathen-gear-qa-20261126` | Alle 73 beobachteten Branchänderungen sind im aktuellen Tree exakt vorhanden, trotz abweichender Abstammung. |
| `asset-payload/nullstand-workplaces-20261129`, `0a03eabc017ae9efad03f25adec10de4c4d9f0b0` | Die beiden ursprünglichen Workplace-GLBs gehören zum gepinnten externen Stager. Ihr Fehlen als gewöhnlicher Hauptbaum-Blob allein belegt keine fehlende Materialisierung; deren tatsächlichen Download prüft der getrennte Build. |

Der aktuelle PR-Zielzweig `integration/nullstand-four-chats-20261129` wurde
zusätzlich bei `75b2eed6e233e38282d21e6da80cfe8a16733b08` gelesen. Seine
15 Änderungen gegenüber `e5e1ae6b356655cd76c1e8cfd09aa74cb9b923eb`
betreffen Governance/Publikation/Tests, keine Spiel-/Assetdatei.
Die fehlenden Pflicht-Gates wurden über `424236126a82324ab2401adfe03c90a24f998034`
zurückgeführt; `6519795711368085deba1b745058bb76e80572c2` schließt die
anschließend unabhängig nachgewiesenen Collector-Grünpfade technisch.

## Tatsächlich getrennt erhaltene ältere Arbeiten

Zwei konkret untersuchte Beiträge bleiben als separate **WIP-/Diagnosevarianten**
erhalten; sie sind keine bestätigten fehlenden Pflichtreparaturen:

- `perf/runtime-optimization-20261126` bei
  `350496da0a518d1444f420e4aca80de3f00af628` enthält zusätzliche
  Weltzustands-/Navigationscaches und einen Runtime-Profilingansatz.
  Der eigene Commit nennt die Arbeit WIP. Der neuere Weltzustand hat deutlich
  erweiterte Validierungs-/Kalender-/Buchungsfunktionen; die alten kompletten
  Dateien sind keine sichere Integrationsbasis.
- `614d846dec6682879776edf54b335568fb316259` enthält in
  `prototype/scripts/rendering/render_bench.gd` (Blob
  `997d0956580e67e0f31efe8c0c391b19d8671b22`) zusätzliche explizite
  Tageszeit-Sicherung/Wiederherstellung und Kamera-Positionsdiagnostik.
  Diese konkrete Diagnosevariante ist im d680-Blob
  `f4c66b4c14a2114a16caef6188be790d9a83a2a5` nicht enthalten.
  Ihre Eignung für die aktuelle echte Sichtprüfung ist separat zu prüfen;
  sie wurde nicht ungeprüft in den APK-Baustand übernommen.

Der ältere alternative `feature/chat-b-village-world-20261123`-Stand
`7ca4873ab8b2d174ffbe7ac475299ae1d6ee1c28` enthält weitere separate
Kindheits-/Handelsmodule und nennt in seiner Einführung ungefähr 100 n. Chr.
Die aktuelle Kampagne besitzt eine andere, jüngere I-00/I-01-/58-v.-Chr.-Anbindung.
Die bloße Abwesenheit der alten Dateinamen belegt keine fehlende aktuelle
Produktfunktion. Diese Linie bleibt erhalten; es wird keine ungeprüfte
Äquivalenz aller Abläufe behauptet.

Ausdrücklich archivierte verworfene Meshstudien, Atelier-.blend-Dateien/
Reviewbilder und segmentierte Hero-Transferarchive wurden als Entwicklungs-
und Herkunftsmaterial bewahrt. Eine Archivdatei ist keine Runtime-Freigabe.
Die Inventur allein bestätigt weder sämtliche Binärübertragungen noch
Geräte-, Grafik-, Animations- oder vollständige Plattformabnahme.
