# AETERNA Evolution: überprüfte Zweigklassifikation

Inventur: 304 GitHub- und 238 GitLab-Branches. Der vollständige gelesene
Namens-/SHA-Bestand sowie die PR-Status ab #218 stehen in
`audit_remote_metadata.json`. Die Inventur ist keine inhaltliche oder visuelle
Freigabe sämtlicher Zweige.

Vergleichsbasis ist `bd4b711560ca798d6163f2f30682d41ebef2606a`,
Tree `640953bca90846de5c4d1bcfa2d97030c7097c26`.

| Entwicklungslinie | Geprüfte Spitze | Klassifikation auf dieser Basis | Technische Begründung / Integration |
|---|---|---|---|
| Fabrica R4 Runtime | `7d2a95fca08c0210b4f5750d11ded31404199af7` | Quellseitig vollständig integriert | Vorfahr, 11 Commits hinter der Basis. Native Weltplatzierung/Android-Nachweise zusätzlich prüfen. Kein älterer Katalog zurückkopieren. |
| CharacterCore Foundation | `db3153cb401963e7e54f1665b00a3efebb6358d9` | Quellseitig vollständig integriert | Vorfahr, 169 Commits zurück. Gemeinsame Autorität erhalten. |
| CharacterCore Phase 1 | `7ad8e47ca5bd6b7f2fb9eef078c1c85173fdee9b` | Quellseitig vollständig integriert | Vorfahr, 172 Commits zurück. Runtimequalität dadurch nicht automatisch bestanden. |
| Blender-Produktion | `9e707d4e9f66a41d77eeb697fc600d20ec394a7b` | Quellseitig vollständig integriert; Eingänge zu materialisieren | Vorfahr, 44 Commits zurück. Generatoren allein sind keine geladenen Modelle. |
| CharacterCore-Adapter-Checkpoint | `b6318e1d95d081820ca134b6952c2330dd1d725d` | Inhalt vorhanden und durch jüngere Adapter ergänzt | Historie divergiert; Dispatcher `prototype/tests/motion_quality_measurement.gd` blobgleich. Aktuelle Adapter existieren bereits. Kein pauschales Merge. |
| Core-Contact-Recovery | `cd08fca0fea4eda65b92c0f410b8b826f619ac56` | Teilweise identisch; ergänzende Prüfbelege; ältere Runtimevarianten | `foot_placement.gd` blobgleich (`d7659ea5a51dda5700cf2ebf0beb0960a516b876`); CharacterCore/LocomotionGraph gegenüber Basis älter. Nur fehlende brauchbare Belege gezielt bewerten. |
| R4-QA-Evidence | `fbc161e57ae2f545031a0b7814423c82ca431d23` | Entwickelt, nicht in Basis integriert; Dokumentation | Echter Nachfolger mit einem Commit und zehn Beleg-/Dokumentdateien. Kein neuer Gameplaystand. |
| APK-Produktionsstandard, PR #232 | `964678ef043406262957fa1c972e3efdda319924` | Entwickelt, nicht in Basis integriert; Dokumentation | Vier Dokumentations-/Anweisungsdateien, keine Spielfunktion. |
| Core-Ground/Retention | `ccc4f37479f4daa9aace1dadec472f87cc019c92` | Divergiert; weiterer Inhaltsvergleich erforderlich | Sechs Commits voraus, 35 hinter der Basis, gemeinsamer Vorfahr `b9d796891260046212e60824b842b5c780692ee2`. Kein ungeprüfter Merge. |

PR-Status zum Inventurzeitpunkt: #218–224 offen, #225 integriert, #226–227 offen,
#228 integriert, #229 offen, #230–231 integriert, #232 offen. Die konkreten
Head-/Base-SHAs und Titel stehen in der maschinenlesbaren Inventur. Ein offener
PR kann bereits in einem anderen Integrationszweig enthaltene Inhalte tragen;
der PR-Zustand allein entscheidet deshalb nicht über eine Übernahme.

Fünf gleichnamige Refs hatten verschiedene Plattformspitzen:
`candidate/aeterna-i02-basket-20261128`,
`feat/kimi-3d-special-operations-20261127`,
`feature/chatgpt-apk-retention-20261130`,
`integration/github-gitlab-quality-local-apk-20261130` und `main`.
Keine Commitparität wurde dafür behauptet und keine dieser Spitzen verändert.

Nicht vollständig untersuchte historische Zweige erhalten ausdrücklich kein
erfundenes Qualitätsurteil. Noch offene Inhalts-/Laufzeitvergleiche und die
durch den Integrationsagenten ausgeführten neuen Änderungen gehören in dessen
gemeinsame Übergabe und Abnahme.

## Erweiterung: alle lokal verfügbaren GitHub-Refs

Nach dem vollständigen Fetch wurden 305 origin-Refs per Ancestry, gesamtem relevanten Tree-Diff und historischer Blob-Präsenz geprüft. Die zusätzliche Spitze ist der inzwischen integrierte Kamera-Nachfolger `3a8dabceaf6a14831fb5303f9ffc25237be5e493`. Die vollständige Tabelle steht in `ALL_BRANCH_REVIEW_20261130.md`, die Pfadmatrix in `all-github-branch-tree-audit.json`. Dieser Zusatz erweitert die ursprünglichen Stichproben; er ist keine erfundene vollständige Inhalts-/Runtimeabnahme aller Zweige.
