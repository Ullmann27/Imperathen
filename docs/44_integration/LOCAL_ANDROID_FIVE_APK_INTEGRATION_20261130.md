# Gemeinsamer lokaler Android-Bau und fünf APK-Fassungen

Stand: 30.11.2026. Dieser Bericht dokumentiert die zusätzliche Integration auf
`integration/github-gitlab-quality-local-apk-20261130`. Er erteilt keine
Spiel-, APK-, Signatur-, Geräte- oder Dual-Plattform-Freigabe.

## Zusammengeführte Quellen

Die gemeinsame Basis ist `d680784f82e721242ed079dd3d9e6c80c18232c1`.
Alle folgenden veröffentlichten Entwicklungslinien bleiben als echte Eltern
des neuen gemeinsamen GitHub-Commits erhalten:

| Linie | Originalcommit |
|---|---|
| CharacterCore, Gait, Ground und lokaler Store | `b9d796891260046212e60824b842b5c780692ee2` |
| Fußkontakte und erhaltene Frontier-Diagnosen | `edb0645666527a051dcd444ffeea600594fa1035` |
| Offiziell gepinnte lokale Android-Toolchain | `96d0d4df77672dd650cd86484d6a970417503f36` |
| Cloud-/lokaler Adapter und kanonische GitLab-Ausführung | `8c9198dd94a2fe91ae825987a6a7afd32b81161a` |
| GitHub-Release-Veröffentlichung und Fünferrotation | `aedf9eec9823a6acf975ba32d15e2effe4895b17` |

Die beiden ergänzenden GitLab-Includes bleiben neben den bestehenden
Quellprüfungen erhalten. Die parallelen Aufträge in `AGENTS.md` wurden vereinigt.
Es wurden keine Originalressourcen, Quellzweige, Schlüssel oder Spielstände gelöscht.
Unangewandte Frontier-Kandidaten bleiben ausschließlich als historische Evidenz
erhalten; sie wurden nicht als bestandene Runtimekorrekturen übernommen.

Der neue Zweigname passt zu den bestehenden GitLab-Pipeline-Regeln. Der feste
`CANONICAL_REF` des ergänzenden manuellen GitLab-Adapters verweist nun ausdrücklich
auf diesen gemeinsamen Zweig. Der zugehörige Test prüft weiterhin eine genaue
feste Ref; Umgebungsvariablen dürfen sie nicht überschreiben. Die vorherige Ref
zeigte noch auf die ältere Basis und hätte die neu zusammengeführten Dateien
nicht ausgeführt. Die Änderung ist eine Quellenkorrektur, keine Aufhebung der
Unterscheidung zwischen tatsächlichem GitLab-Steuercommit und GitHub-Produktcommit.

## Eine maßgebliche Fünferrotation

`config/apk-retention.json`, `tools/apk_retention.py` und der vorhandene Publisher
bleiben der einzige aktive Bestandsführer für veröffentlichte Produktversionen.
Die Reihenfolge stammt aus GitHubs `published_at` und Release-ID. Erst nach
vollständiger Byte-Rückleseprüfung der neuen gebundenen APK darf genau die älteste
verwaltete APK-Asset-ID entfernt werden. Fehlerhafte Kandidaten verdrängen keine
gute Fassung. Kleine Freigabe- und Herkunftsbelege bleiben erhalten.

Die ergänzende lokale Implementierung bleibt unangeschlossen. Sie verwendet jetzt
das eindeutige Schema `imperathen.apk-local-cache/v1` und meldet ausdrücklich
`scope: local_cache_and_transport`, `release_inventory_authority: false` und
`product_release_approved: false`. Ihre Bauzeitreihenfolge und QA-Zulassung ersetzen
keinen veröffentlichten Produktbestand. Historische lokale Ledger werden ohne
Migration oder Löschung abgelehnt.

Die Namenskollision der beiden Testdateien wurde verlustfrei aufgelöst:
`tests/apk_retention_test.py` prüft weiterhin die Remote-Veröffentlichung;
`tests/apk_retention_local_store_test.py` prüft die lokale Implementierung
(heute `tests/apk_retention_local_test.py`, alle Methoden erhalten).
Alle 27 ursprünglichen lokalen Testmethoden sind wörtlich erhalten. Vier neue
Regressionen prüfen zwei echte FIFO-Eingänge, das getrennte Schema und den
unveränderten historischen Store. Beide FIFO-Öffnungen verwenden zusätzlich
`O_NONBLOCK`, bevor die bestehende Prüfung auf reguläre Dateien erfolgt.
Gegen den alten Code blockierten beide begrenzten Proben; nach der Reparatur
bestehen sie. Änderungen am lokalen Modul lösen nun beide bestehenden
Retention-Testworkflows ebenfalls aus.

Die historischen unverwalteten APKs wurden nicht automatisch zertifiziert oder
gelöscht. Solange sie vorhanden sind, wird keine globale Begrenzung sämtlicher
Altdateien auf fünf behauptet. Die Rotation wurde nicht durch einen Timer oder
eine dauernde Neubauschleife ersetzt.

## Tatsächlich bestandene Kontrollen

Auf dem zusammengeführten Stand bestanden **202 Python-Tests**:

| Bereich | Tests |
|---|---:|
| Remote-Retention, Publisher-Anschluss und lokaler Cache | 73 |
| Bestehender Village-Publisher | 11 |
| Sichere Toolchain-Archive | 6 |
| Android-Version aus dem Quellpreset | 4 |
| Android-Signaturidentität | 22 |
| Ausdrücklicher Testkandidatenstatus | 7 |
| Frische kanonische GitHub-Quelle | 11 |
| Cloud-/lokaler Workflowadapter | 22 |
| Unveränderte strenge Releaseabnahme | 25 |
| Dual-Plattform-Herkunft | 21 |

Der Architekturindex wurde gebaut, mit allen **14 Generatorregressionen** geprüft
und erneut mit `--check` bestätigt: **280 Runtime-Skripte**. `git diff --check`
bestand. Die maschinenlesbare Quittung und tatsächlichen Testprotokolle stehen
unter `evidence/local_android_integration_20261130/`.

Diese Tests verwenden für Veröffentlichungen synthetische Fixtures. Sie haben
keine echte APK erzeugt, freigegeben, veröffentlicht oder gelöscht. Ältere
native Messungen mit anderen Core-Hashes werden nicht als neue Integrationsabnahme
ausgegeben.

## Verifizierte lokale Bauwerkzeuge und konkrete Grenze

Der vorhandene Recovery-Installer aus `96d0d4df…` wurde unverändert benutzt:
offizielle Godot-Engine **4.7.2**, Temurin-JDK **17.0.21.1+2**, Android API **35**,
Build-Tools **35.0.1**, Platform-Tools **37.0.3**, passende Android-Templates.
Offizielle Archivmetadaten wurden erneut geprüft. Nach der Installation wurden
alle **11.805 deklarierten Dateien** vollständig nach SHA-256 erneut gelesen;
Engine, Java, javac, keytool, apksigner, aapt und adb wurden tatsächlich ausgeführt.
Der ursprüngliche Installationsbeleg hat SHA-256
`f9b3acfd3404192339d3fe127e1e22b852d1331c5925685a89054f60ad720c2c`.

Blender, ffmpeg sowie NumPy/SciPy/Pillow in System-Python sind ausführbar. Die
fehlenden Xvfb-/Mesa-Werkzeuge wurden aus signatur- und SHA-geprüften offiziellen
Debian-Paketen isoliert installiert. Der zusätzliche Host-Bindungsbeleg hat
SHA-256 `0710b037f9bdb341eb0a7513eb1703ff39d455ddcf7eaa894e5644f8eea4f4c8`.

Die unveränderte native Pflichtprobe `xvfb-run -a glxinfo -B` scheitert jedoch:
Die Runtime verweigert schon `socket(AF_UNIX, SOCK_STREAM)` mit
`PermissionError: [Errno 1] Operation not permitted`. Xvfb kann dadurch keinen
Listening-Socket anlegen. Das ist eine tatsächlich gemessene lokale
Ausführungsbeschränkung, keine bestandene Bildprüfung und kein nachgewiesener
Spiel-Renderingfehler. Es wurden keine alternativen Transporte oder
Berechtigungsänderungen versucht. Die Protokolle halten `all_passed: false` fest.

## Drei simulierte Review-Perspektiven

1. **Quellintegration und Architektur:** Alle fünf Entwicklungslinien wurden
   anhand ihrer tatsächlichen Gitbäume verglichen. Originalworkflow,
   Quellidentitätsprüfungen und Motion-Gate sind bytegleich zur Basis. Der
   Motionvertrag ergänzt erforderliche Checks und entfernt keine. Die passende
   FootPlacement-/FootAlignment-Kombination ist erhalten.
2. **Veröffentlichung und Datenbestand:** Remote-Releasebestand und lokaler Cache
   besitzen getrennte Zuständigkeiten und Schemas. Beide ursprünglichen
   Testsuiten bleiben erhalten. FIFO-Blockade, unmarkierter Altbestand und
   tatsächliche Downloadprüfung sind gesondert berücksichtigt. Keine reale
   Löschung erfolgt aus einem Fixtureergebnis.
3. **Bau und Herkunft:** Toolchain und Hostbefehle wurden real geprüft.
   Die fehlgeschlagene Framebufferprobe bleibt rot. Ein zusätzlicher lokaler
   oder kanonischer GitLab-Lauf darf weder GitHub-CI vortäuschen noch verschiedene
   Commit-IDs als identisch ausgeben. Die bestehenden Produktgrenzen bleiben
   bestehen; es erfolgt kein automatischer Wechsel zu einem schwächeren Rezept.

Der letzte reale GitLab-Lauf von PR #228/MR !203 bestand 99 Werkzeugtests,
scheiterte aber weiterhin an der tatsächlichen GitHub-/GitLab-Commitidentität.
Der GitHub-Lauf startete laut Check-Annotation wegen einer Kontosperre im
Abrechnungsbereich nicht. Diese historischen Infrastrukturbelege ersetzen keinen
neuen Bau dieses gemeinsamen Standes. Der nächste Schritt ist der tatsächliche
quellgebundene Bau und die erneute native Spielprüfung.


## Erster tatsächlicher Bauversuch und Fixture-Reparatur

Der zusätzliche gemeinsame GitHub-Commit ist
`9d91f9d20a87213b051153daf7221f4961c13789` mit Tree
`0c75cba118cf7fa5adf5de91d97e13522a41ebed`, gesichert in Draft-PR #229.
Commitobjekt, vollständiger Tree und alle fünf geordneten Eltern wurden über
GitHub zurückgelesen. Ein eigener frischer vollständiger Checkout enthielt
6.015 geprüfte Git-Einträge. Der vorhandene lokale Adapter führte am 30.11.2026
von 09:48:51 bis 09:49:45 UTC das unveränderte `release/build`-Rezept aus.

Quellenprüfung, Nullstand-Preflight und die exakt gepinnten Taberna-/Fabrica-
Eingänge bestanden. Der nächste Schritt führte 298 Android-Tests aus und
stoppte korrekt bei drei Fehlern. Die vorhandene Dialog-Promotionfixture enthielt
weder Versionsfelder im simulierten Toolchain-Datensatz noch den dekodierten
Manifestblock. Daher erreichte sie nach der neuen Versionskontrolle nicht mehr
die beabsichtigten drei Dialogfehlerfälle. Es handelte sich nicht um einen
nachgewiesenen Fehler einer realen APK-Version.

Die enge Reparatur betrifft ausschließlich
`tests/android_authored_dialogue_payload_test.py`: Sie bindet ihre synthetische
Version an die tatsächlich benannte Android-Exportvorgabe und liefert dieselben
Daten als dekodierten Manifestblock. `verify_version_identity`, Produktionscode,
Signaturprüfung und sämtliche negativen Versionstests bleiben unverändert.
Die drei ursprünglichen Fehler wurden vor der Korrektur reproduziert; danach
bestanden 11 Dialog-, vier Versions- und 22 Signaturtests. Die Dialogsuite wurde
auch nach Übernahme in die gemeinsame Integration erneut mit 11/11 bestätigt.

Die unveränderten Fehlprotokolle, Source-/Toolchainbindung, tatsächliche Laufzeit
und Reparaturbelege liegen unter `evidence/local_android_first_build_20261130/`.
Der Ressourcenwächter musste nicht eingreifen; der Toolchain-Beleg war nach dem
Versuch unverändert. Es wurde vor Engineprüfungen und APK-Export angehalten.
Dieser Versuch ist daher kein APK-Build-Erfolg und keine Veröffentlichung.
