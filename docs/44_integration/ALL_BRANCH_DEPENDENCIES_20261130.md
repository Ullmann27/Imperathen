# IMPERATHEN: Umfangsnachweis der GitHub-Zweigabhängigkeiten

**Metadatenprüfung vom 2026-11-30T10:49:36.731572+00:00. Alle 290 im bereitgestellten Repository vorhandenen GitHub-Remotezweige wurden geprüft. Keine Produkt-, Test- oder Branchänderung durch die Prüfung.**

## Ergebnis

| Prüfumfang | Tatsächlicher Befund |
|---|---:|
| `refs/remotes/github/` | 290 |
| Eindeutige Commit-Hashes | 284 |
| Eindeutige Git-Trees | 283 |
| Traversierte Tree-Einträge über diese 283 Trees | 1.125.685 |
| Gitlinks, Modus `160000` | **0** |
| Dateien namens `.gitmodules`, auch in Unterverzeichnissen | **0** |
| Eindeutige `.gitattributes`-Blobs | **2** |
| Zweige mit mindestens einer `.gitattributes` | 284 |
| Zweige ohne `.gitattributes` | 6 |
| LFS-Filter-/Diff-/Merge-Regeln in diesen Dateien | **0** |
| Offensichtliche Schlüssel-/Keystore-Dateipfade nach dokumentiertem Namensmuster | **0** |

Die vollständigen 290 Ref-Namen mit Commit- und Tree-Hashes sowie sämtliche 283 Tree-Zuordnungen stehen im [maschinellen Beleg](evidence/cloud_consolidation_20261130/all_branch_dependencies.json). Die Zahl der traversierten Einträge zählt gemeinsame Dateien erneut, wenn sie in unterschiedlichen Trees vorkommen; sie ist keine Zahl einzigartiger Assetdateien.

## Tatsächlich gelesene Attributdateien

- `.gitattributes`: Git-Blob `cf1ea7cfbbe20cdb5954ed8142d43a6f5d28a86f`, **163 Bytes**. Deklariert LF-Text für GDScript, Szenen, Godot-Konfiguration, Markdown, Python und JSON sowie `binary` für GLB, Blend, WAV und PNG. `binary` ist keine LFS-Filterdeklaration.
- `docs/19_motion_combat/integration/.gitattributes`: Git-Blob `cf30e67fb4f7b531796adc6d33744ac5418010a1`, **97 Bytes**. Enthält ausschließlich Kommentar und `*.patch -whitespace`. Dieser kleine Blob fehlte lokal; ausschließlich seine exakte [GitHub-Blob-URL](https://api.github.com/repos/Ullmann27/Imperathen/git/blobs/cf30e67fb4f7b531796adc6d33744ac5418010a1) wurde gelesen. Der Git-Blob-SHA-1 wurde aus Typheader, Länge und tatsächlichen Bytes neu berechnet und stimmt exakt.

Zusammen wurden **260 Bytes Konfigurationsinhalt** gelesen. Die sechs Zweige ohne Attributdatei sind:

- `docs/bootstrap-governance-20261122` — `a3e036ba24b99416b016337d81ab2b4067350fa3`
- `feat/entry-foundation-three-agents-20261122` — `201298a7c8b11a70c503fe5e68da292dca055ea1`
- `feat/visual-quality-three-agents-20261122` — `1afdbf45afb66495d6433eb51d4ec1e35dbb411f`
- `hoplite/pantikapaion-bosporos-45f18bd6` — `7c53d286e99ecaefc9cc2b73cc4b0fc126d58ed2`
- `main` — `e9e1bb16da02de9217e422fa013fdafdb5b80a80`
- `test/kimi-api-smoke-20261127` — `d8b96bfa96b98489f3acedf8c34f35082dfa9a25`

## Kanonische Trackingrevision zum Prüfzeitpunkt

Der vorhandene Ref `refs/remotes/github/integration/github-gitlab-quality-20261130` und der Git-HEAD zeigten beide auf:

- **Commit:** `d680784f82e721242ed079dd3d9e6c80c18232c1`
- **Tree:** `7636b74a7599bb31361dd059a3da67d85e661f59`
- **Tree-Einträge:** 5.871

Auch dieser konkrete Tree enthält die beiden oben genannten Attributdateien und **keine Gitlinks, keine `.gitmodules`, keine LFS-Regeln und keine vom dokumentierten Dateinamenmuster erfassten Schlüsselpfade**. Uncommittete Integrationsarbeit im Arbeitsverzeichnis wurde nicht als Bestandteil dieser Revision ausgegeben. Eine spätere endgültige Konsolidierungsrevision muss erneut konkret bezeichnet und geprüft werden.

## Methode und Aussagegrenzen

Jeder unterschiedliche Tree wurde mit `git ls-tree -r -z --full-tree <tree>` gelesen. `GIT_NO_LAZY_FETCH=1` und `GIT_OPTIONAL_LOCKS=0` waren für lokale Git-Aufrufe gesetzt. Es gab **kein `ls-tree -l`**, keine ungezielte Größen-/Inhaltsabfrage aller Blobs und keinen Abruf von Promisor-Modellen, Texturen, Sprachaufnahmen oder anderen gewöhnlichen Assetblobs. Nur die zwei eindeutigen Attributdateien wurden inhaltlich gelesen.

Die Prüfung gilt für **sämtliche lokal vorliegenden GitHub-Zweigspitzen**. Sie behauptet weder einen erneuten vollständigen Remote-Ref-Abgleich noch eine Untersuchung sämtlicher historischer Vorfahren oder ausschließlich auf GitLab vorhandener Zweige.

Schlüsselpfade wurden allein anhand offensichtlicher Endungen bzw. Namen wie `.jks`, `.keystore`, `.p12`, `.pfx`, `.pk8`, `.p8`, `.key`, `.pem`, `id_rsa`, `id_ed25519` und Schlüsselkonfigurationsnamen gesucht; der genaue reguläre Ausdruck steht im JSON. **Keine Geheimnis- oder Schlüsseldatei wurde inhaltlich gelesen.** Unauffällig benannte eingebettete Geheimnisse sind damit nicht ausgeschlossen.

Keine LFS-Regel und kein Gitlink bedeutet nicht, dass alle externen Assetpakete vollständig übertragen oder alle gewöhnlichen Dateien auf LFS-Zeigertext geprüft wurden. Die bereits getrennt durchgeführten Paket-/SHA-/Buildnachweise bleiben dafür erforderlich. Ebenso sind dies keine APK-, Signatur-, Laufzeit- oder Geräteprüfungen.
