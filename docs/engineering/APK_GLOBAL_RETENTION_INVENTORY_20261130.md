# IMPERATHEN: historische APK-Inventur und globale Fünfergrenze

**Stand: 30.11.2026, 10:32:37 UTC. Ausschließlich lesende Inventur; keine APK heruntergeladen, keine APK neu freigegeben und keine Datei gelöscht.**

Die GitHub-API enthält **12 Releases, 72 Release-Assets und 13 APK-Dateien mit zusammen 1.975.988.867 Bytes**. Die 45 kleinen JSON-/TXT-Begleitdateien wurden vollständig per öffentlichem HTTPS gelesen. Alle 1.827.352 gelesenen Bytes stimmen je Datei mit der veröffentlichten Größe und SHA-256 überein. Die übrigen 59 Nicht-APK-Assets bleiben erhalten; dazu gehören auch die geprüften Begleitdateien.

Für **keine** der 13 APKs erfolgte in dieser Inventur ein vollständiger Byte-Readback, eine erneute Signaturprüfung oder eine Manifestprüfung. Provider-Digests, alte Berichte und grüne Workflow-Metadaten ersetzen das nicht. Die globale Fünfergrenze ist derzeit **nicht nachgewiesen**: andere Speicherorte wurden in diesem Teilauftrag nicht inventarisiert, Altversionen nicht in einen verwalteten Erfolgsbestand übernommen und Löschungen nicht ausgeführt.

## Beleg und Sortierung

Der vollständige maschinenlesbare Beleg liegt in [APK_GLOBAL_RETENTION_INVENTORY_20261130.json](evidence/apk_global_retention_inventory_20261130.json). Er enthält alle 72 Asset-IDs, alle 13 APK-Metadaten mit Hash/Größe/URLs, die 45 vollständigen Begleitdatei-Readbacks mit Prüfsummen, Quell- und Workflowbezüge, die angebotenen GitHub-Funktionen und den bedingten Löschplan. Die Begleitdateien sind über ihre unveränderten Release-URLs und SHA-256 reproduzierbar.

Primärquelle: [vollständige Release-Liste](https://api.github.com/repos/Ullmann27/Imperathen/releases?per_page=100). Sortiert wird absteigend nach `release.published_at`, danach nach `asset.created_at` und Asset-ID. Das ist eine nachvollziehbare Veröffentlichungsreihenfolge, **keine Reihenfolge erfolgreich abgenommener Builds**. Alle zwölf Einträge sind als Prerelease veröffentlicht. Die zwei APKs im Grafik-Release haben verschiedene Bytes und zählen hier als zwei APK-Versionen.

## Die fünf jüngsten APK-Dateien nach Metadaten

| Rang | Veröffentlichung UTC | Quelle | APK-Asset-ID | Größe | Paketnachweis |
|---|---|---|---:|---:|---|
| 1 | 2026-11-25 18:24:27 | [`7d01a4f1`](https://github.com/Ullmann27/Imperathen/commit/7d01a4f15e2b17a14913b2ed4d92de8c715e479e) | [792645458](https://github.com/Ullmann27/Imperathen/releases/download/first-play-qa-7d01a4f1/IMPERATHEN-UNRELEASED-QA-7d01a4f1-arm64.apk) | 329.978.137 B | `at.heinz.imperathen.qa` – Bauquelle, Binärmanifest offen |
| 2 | 2026-11-25 17:41:00 | [`db146476`](https://github.com/Ullmann27/Imperathen/commit/db146476a33d424659cdb3c1d4147ac1e8a54e0e) | [792501047](https://github.com/Ullmann27/Imperathen/releases/download/first-play-qa-db146476/IMPERATHEN-UNRELEASED-QA-db146476-arm64.apk) | 329.670.843 B | `at.heinz.imperathen.qa` – Bauquelle, Binärmanifest offen |
| 3 | 2026-11-24 10:25:31 | [`7c3194db`](https://github.com/Ullmann27/Imperathen/commit/7c3194db13acef2702e5e92336b94e9be41c7b58) | [786708256](https://github.com/Ullmann27/Imperathen/releases/download/cc0-motion-2026-11-24-7c3194db/IMPERATHEN-7c3194db-arm64.apk) | 184.262.016 B | `at.heinz.imperathen` – historischer Validatorbericht |
| 4 | 2026-11-24 10:13:57 | [`e2f78833`](https://github.com/Ullmann27/Imperathen/commit/e2f78833ca355076d43aeb200dbff4b5372ab855) | [786670425](https://github.com/Ullmann27/Imperathen/releases/download/motion-combat-2026-11-24-e2f78833/IMPERATHEN-e2f78833-arm64.apk) | 183.872.384 B | `at.heinz.imperathen` – historischer Validatorbericht |
| 5 | 2026-11-24 07:37:36 | [`c28f345a`](https://github.com/Ullmann27/Imperathen/commit/c28f345a28a80f3e8d48f51ac6455b27b858fa35) | [786186723](https://github.com/Ullmann27/Imperathen/releases/download/living-village-2026-11-24-c28f345a/IMPERATHEN-c28f345a-arm64.apk) | 183.851.518 B | `at.heinz.imperathen` – historischer Validatorbericht |

Diese fünf Dateien umfassen **1.211.634.898 Bytes**. Ihre Tags wurden über die Git-Ref-API als direkte Verweise auf die angegebenen vollständigen Commit-Hashes bestätigt. Die Git-Trees der fünf Quellen wurden separat abgefragt:

| Quellcommit | Git-Tree |
|---|---|
| `7d01a4f15e2b17a14913b2ed4d92de8c715e479e` | `a283b7e8ab3abeeef5353209e00c4755ef1b47b7` |
| `db146476a33d424659cdb3c1d4147ac1e8a54e0e` | `bf0566ea5e33e1706c47cb6d766c0c7edf303076` |
| `7c3194db13acef2702e5e92336b94e9be41c7b58` | `7ac2763e19efe682c898e8e9dd923e94defaa4ad` |
| `e2f78833ca355076d43aeb200dbff4b5372ab855` | `5868eecb2f5f41268b926feff4f7243cad72f742` |
| `c28f345a28a80f3e8d48f51ac6455b27b858fa35` | `4c33324606a5994793484212d88748fc9d4487e5` |

### Belegter Prüfstatus und Signaturgrenzen

**7d01a4f1 und db146476:** Die Releases nennen ausdrücklich separate QA-Apps und eine offene Bewegungs-/Fold7-Abnahme. Die gepinnten Quellen `.github/workflows/fold7-unreleased-qa.yml` und `tools/build_unreleased_city_qa.py` verwenden `at.heinz.imperathen.qa` und pro Lauf einen temporären separaten QA-Schlüssel. Das belegt die Bauabsicht, noch nicht Paketkennung oder Zertifikat der hier nicht gelesenen APK-Bytes. Die Release-Assets enthalten nur Prüfsummen und Figuren-/Mocapstatus. Vollständiger Buildreport, APK-Validatorreport und die im Workflow erzeugte `qa-signing-certificate.txt` wurden nicht mit veröffentlicht.

Für dieselben beiden Quell-SHAs sind die isolierten QA-Push-Builds erfolgreich, die zusätzlichen Fold7-Kandidaten-PR-Prüfungen jedoch fehlgeschlagen:

| Quelle | Isolierter QA-Push-Build | Zusätzlicher Fold7-Kandidatenlauf |
|---|---|---|
| `7d01a4f1` | [45673552130: success](https://github.com/Ullmann27/Imperathen/actions/runs/45673552130) | [45673572576: failure](https://github.com/Ullmann27/Imperathen/actions/runs/45673572576) |
| `db146476` | [45666275995: success](https://github.com/Ullmann27/Imperathen/actions/runs/45666275995) | [45666289036: failure](https://github.com/Ullmann27/Imperathen/actions/runs/45666289036) |

Die tatsächliche Ursache dieser historischen Fold7-Lauffehler wurde in diesem Inventurauftrag nicht neu untersucht. Ihr Status verbietet aber eine pauschale Behauptung, alle relevanten Prüfungen dieser APK-Quellen seien grün.

**7c3194db, e2f78833 und c28f345a:** Die vollständig gelesenen alten Build- und Validatorberichte passen jeweils zu APK-Dateiname, Metadaten-SHA-256, Größe und Quelle. Sie nennen `at.heinz.imperathen`, Debug-Builds und bestandene statische Prüfungen. Die alten Godotberichte weisen 57, 56 beziehungsweise 55 erfolgreiche Gruppen aus; ihre gespeicherten Logs enthalten keine `SCRIPT ERROR`-/`Parse Error`-/`ERROR:`-Marker. Die zugehörigen GitHub-Buildläufe [45372220049](https://github.com/Ullmann27/Imperathen/actions/runs/45372220049), [45370330403](https://github.com/Ullmann27/Imperathen/actions/runs/45370330403) und [45346978369](https://github.com/Ullmann27/Imperathen/actions/runs/45346978369) sind aktuell als erfolgreich mit genau dem jeweiligen Quell-SHA abrufbar. Diese Prüfungen wurden hier nicht erneut ausgeführt und beweisen keine heutige GitLab-/Motion-Abnahme.

Alle sechs vorhandenen historischen APK-Validatorberichte protokollieren `apksigner verify --verbose`, v2/v3-Erfolg und einen Signer. Sie enthalten **keine Zertifikat-SHA-256-Werte**, da `--print-certs` fehlt. `META-INF/IMPERATH.RSA` ist ein Dateiname, kein Identitätsnachweis. Daher bleiben **sämtliche tatsächlichen Signaturkohorten unbestimmt**; gleiche Paketnamen oder Debug-Bezeichnungen beweisen keine Update-Kompatibilität.

Die Emulatorberichte betreffen primär eine separate Emulator-APK mit anderem Hash. Ein eigener Untereintrag bindet die veröffentlichte ARM64-APK an einen Start unter Übersetzung auf einem x86_64-Emulator. Das ist ausdrücklich keine physische Fold7-/ARM64-/Thermalabnahme.

## Bedingter Plan: die acht älteren APK-Dateien

**Keiner dieser Einträge ist jetzt zur Ausführung freigegeben.** Diese Liste bestimmt die exakten APK-Ziele für eine spätere kontrollierte Migration von derzeit 13 GitHub-APKs auf fünf, nachdem die erforderlichen Erfolgs-, Readback-, Signatur-, Adoptions- und globalen Bestandsnachweise vorliegen. Sie löscht keine Releases, Tags, Quellen, Berichte oder Asset-Pakete.

| Rang | Release-ID | APK-Asset-ID | APK-Datei | Metadatenbytes |
|---|---:|---:|---|---:|
| 6 | 455596672 | **783416259** | `IMPERATHEN-3325a0b3-arm64.apk` | 150.596.125 |
| 7 | 455442520 | **782993661** | `IMPERATHEN-e1b1c1fb-arm64.apk` | 150.393.060 |
| 8 | 454684839 | **780174386** | `IMPERATHEN-d54478ec-arm64.apk` | 107.809.778 |
| 9 | 454604796 | **779797799** | `IMPERATHEN-49f4cbb5-arm64-vulkan.apk` | 82.428.719 |
| 10 | 454604796 | **779797798** | `IMPERATHEN-49f4cbb5-arm64.apk` | 82.424.623 |
| 11 | 454571465 | **779637169** | `IMPERATHEN-ebefe0b7-arm64.apk` | 67.301.191 |
| 12 | 454560385 | **779580328** | `IMPERATHEN-a2d321d8-arm64.apk` | 64.802.890 |
| 13 | 454547086 | **779523515** | `IMPERATHEN-02c56681-arm64.apk` | 58.597.583 |

Die acht Kandidaten umfassen **764.353.969 Bytes**. Ihre vollständigen SHA-256-Werte, erwarteten Änderungszeitpunkte, Quellcommits und exakten Asset-DELETE-Endpunkte stehen im JSON-Beleg. Die beiden Grafikvarianten gehören zu demselben Release `454604796`; ein Löschen des ganzen Releases wäre deshalb und wegen seiner Nicht-APK-Assets unzulässig.

### Nach erfolgreicher Veröffentlichung eines zusätzlichen neuen APKs

Ein neues, tatsächlich validiertes, dauerhaft gespeichertes und vollständig zurückgelesenes APK auf GitLab oder einem anderen Speicherort macht aus 13 zunächst **14** Versionen. Fünf GitHub-APKs plus dieses neue APK wären **sechs** und erfüllen den globalen Auftrag nicht. Unter sonst unveränderten Bedingungen bestünde die globale jüngste Fünfergruppe aus dem neuen APK und den historischen Rängen 1–4.

Dann kommt **Asset `786186723` (`IMPERATHEN-c28f345a-arm64.apk`, 183.851.518 Bytes)** als neunter bedingter Kandidat hinzu. Die neun alten Kandidaten umfassen zusammen **948.205.487 Bytes**. Vorher müssen andere Provider vollständig abgeglichen, identische Kopien per tatsächlichem SHA-256 zugeordnet und die verbleibenden alten APKs ausdrücklich übernommen werden. Ein separates QA-Paket ist dabei kein Ersatzbeweis für ein Produktionsupdate oder einen benötigten Rollback mit bestimmter Signatur.

## Noch offene Nachweise und sichere Ausführung

1. Den globalen Bestand über GitHub, ausschließlich den verwalteten GitLab-QA-Paketnamen, die tatsächlichen APK-Dateien an anderen verwendeten Speicherorten und den lokalen verwalteten Store zusammenführen. Bytes identischer Kopien erst nach echtem SHA-256-Readback zuordnen. Mehrere getrennte Fünferkontingente ergeben keinen globalen Fünferbestand.
2. Neues APK vollständig validieren, signieren und mit vollständigem Builder-/Validator-/Quellbeleg binden; erfolgreich dauerhaft hochladen und vollständig per GET bis EOF mit identischer Größe/SHA-256 zurücklesen. Fehlversuche verändern den alten Bestand nicht.
3. Beizubehaltende historische APKs vollständig zurücklesen, mit `apksigner verify --print-certs` prüfen, ihr tatsächliches Manifest auslesen und ihre Quellen-/Buildnachweise binden. Aktuell fehlt dieser neue Bytebeweis bei allen 13 Dateien. Zertifikate nicht aus Aliasnamen ableiten.
4. Historische Objekte ausdrücklich in den einen verwalteten Erfolgsbestand übernehmen. Der bereits vorhandene GitHub-Backendvertrag lautet `legacy_policy: inventory_only_not_auto_adopt`; diese Inventur ändert ihn nicht und erzeugt keine künstlichen Erfolgsbelege.
5. Unter globalem Lock den genauen Plan atomar sichern und unmittelbar vor jeder Aktion Asset-ID, Release-ID, Name, Größe, erwarteten Hash und Änderungszeitpunkt neu prüfen. Nur die ältesten zulässigen Überschuss-APK-Assets dürfen weichen; alle 59 Nicht-APK-Assets bleiben erhalten.
6. Nach tatsächlichem DELETE dessen Erfolg und anschließend GET404 für genau die gelöschte Asset-ID feststellen. Erst ein erneuter vollständiger Providerabgleich erlaubt die Aussage „global fünf“. Fehlende Rechte oder nicht verfügbare Transporte bleiben ein offener Blocker und lösen keine Berechtigungsänderung aus.

## Verfügbare Löschfunktion

Die tatsächlich angebotenen **89 GitHub-Funktionen** wurden geprüft. Sie enthalten **keine gezielte Release-Asset-Löschung**. `mcp__codex_apps__github_fetch` unterstützt die benötigten Bestandsabfragen nur per GET. `mcp__codex_apps__github_delete_file` löscht Repositorydateien über die Contents-API und ist kein Ersatz für Release-Asset-DELETE.

Die [offizielle GitHub-Dokumentation](https://docs.github.com/en/rest/releases/assets?apiVersion=2026-03-10) beschreibt `DELETE /repos/{owner}/{repo}/releases/assets/{asset_id}` mit Repositoryberechtigung `Contents: write`, Erfolg 204 und fehlendem Asset 404. Dieser Endpunkt wird von den hier angebotenen GitHub-Funktionen nicht zur Mutation bereitgestellt. Das ist eine Aussage über die vorhandene Schnittstelle, keine ungeprüfte Aussage über Rechte des Benutzerkontos. Ein tatsächlicher DELETE-Aufruf und eine Berechtigungsänderung wurden nicht versucht.

## Unveränderter Abschluss dieses Teilauftrags

**0 APK-Downloads, 0 neue APK-Freigaben, 0 Löschungen, 0 neue Signaturschlüssel, 0 Berechtigungsänderungen.** Geändert werden ausschließlich diese Inventurdokumente. Laufzeitquellen, Qualitätsgrenzen, Registry-/lokale Retentionsmodule, Quellzweige und bestehende Veröffentlichungen bleiben unberührt. Die vorliegende Liste macht die nächsten notwendigen Nachweise und die exakten späteren Löschziele prüfbar; sie behauptet keinen bereits erreichten globalen Fünferbestand.
