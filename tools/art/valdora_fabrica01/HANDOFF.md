# Fabrica01 – Produktionsrevision 3, bestätigter CI-Lauf e1c08d2

Stand: 29.11.2026. Eigenständige Schmiedewerkstatt; bestehende Weltgebäude bleiben erhalten. **Der aktuelle CI-Export hat den tatsächlichen Godot-Import, den sichtbaren Außen-/Innenrender und alle neun Einzelimporte bestanden.** Historische, vollständige Material-/AAA-, Gameplay-, LOD- und Android-Abnahme bleiben offen.

## Primärer tatsächlich geprüfter Export

Quelle: `e1c08d2a16bcf77ae231193a09488c766e02d26d`; [CI-Lauf 46282150368](https://github.com/Ullmann27/Imperathen/actions/runs/46282150368). [Haupt-GLB](https://drive.google.com/file/d/14PWr65y6KquuTHdzrdxEz76kgz9K0qJs/view) und [editierbare Blenderdatei](https://drive.google.com/file/d/10iyZgydL9Dloo7IQCu2lmw2pDUMunSZC/view) sind einzeln und im [vollständigen CI-Familienpaket](https://drive.google.com/file/d/1Yg_t9DOu-YDZ2bP3UJFWV70Rops1mwO4/view) gesichert. Der lokale Prüfpfad ist `artifacts/ci_46282150368/fabrica/`; die versionierten Berichte liegen unter `docs/44_integration/evidence/aeterna_20261129/ci_e1c08d2/`.

| Datei | SHA-256 |
| --- | --- |
| `valdora_fabrica_01.glb` | `2d98af223b3797a6e4e6484161378f4d1de3b884fe80e01f2bf47f3922bac3d3` |
| `valdora_fabrica_01.blend` | `a67d8fe67c26d8c75939ad6bce459399a736376627810816f3c417f0c47b57a8` |
| `engine_contract.json` | `6c5e8b3a4a4e3768f555739a00098882baf8202138ff62f3d341d30c04a5d96e` |

Der Haupt-GLB enthält **67.267 Dreiecke, 82 Meshes, 113 Surfaces, 24 Materialien**, 50 eingebettete Bilder und 24.344.064 Byte. Acht neutrale CPU-Cycles-Ansichten, Texturen, acht Werkzeug-GLBs und der separate animierte Doppelblasebalg sind vorhanden. Vollständige Dateihashes und Historie: [production_evidence.json](production_evidence.json).

Das Familien-ZIP enthält 129 unveränderte CI-Mitglieder sowie ein zusätzliches Manifest: 85.260.267 Byte, SHA-256 `5a74cd9056e30e329c1ac936e31d617830c000bc1db0271dfa1f34bd400d7d31`. CRC und Originalmitgliedbytes sind geprüft. Alle drei CI-Pakete sowie der separate Haupt-GLB und die Blenderdatei wurden nach Upload vollständig erneut gelesen und anhand Größe/SHA-256 bestätigt; Beleg: `docs/44_integration/evidence/aeterna_20261129/ci_e1c08d2/drive_readback.json`.

## Ursachenbehebung statt Culling-Ausnahme

Der unveränderte CI0160-GLB hatte 2.132 stark abwärts gerichtete Dreiecke im Hauptdach. Vor dem bisherigen globalen BMesh-recalc waren die 7.720 authored Dachpolygone korrekt ausgerichtet; der Schritt kehrte 3.192 Source-Faces um. Ein Toleranz-Welding mit 1e-7 hatte viele faceweise duplizierte Vertices nicht verbunden. Dadurch behandelte die globale Neuberechnung auch geschlossene Sparren als unzusammenhängende offene Inseln. Die unabhängige Prüfung bestätigte denselben Fehler bereits in der gespeicherten Blendergeometrie.

`surface_orientation.py` verwendet einen exakten Koordinaten-Adjazenzgraphen ausschließlich zur Analyse. Rendervertices und UV-Nähte werden nicht verschweißt. Nur eindeutig geschlossene orientierbare Komponenten erhalten eine über signiertes Volumen belegte Außenrichtung. Offene, nicht-manifold und nicht eindeutig voluminöse Komponenten behalten ihre authored Ausrichtung. Die spätere Maskentessellation führt keine erneute globale Normalenreparatur aus.

Der unabhängige Blender-Gegentest korrigierte am alten Rafter-Mesh 609 widersprüchliche gemeinsame Kanten auf null, bei unveränderten 2.273 Vertices, 1.188 Faces und 1.782 geometrischen Kanten. 441 Faces in 27 geschlossenen Komponenten wurden umgekehrt. Materialien, Original-UVs, eine zusätzlich injizierte UV-Ebene und Corner-Farben blieben pro ursprünglicher Face erhalten. Alle 765 offenen alten Dachkomponenten blieben im Helper unverändert; der neue Build verwendet deren ursprünglich korrekte authored Windung.

16 wiederholte Ecken in bereits degenerierten planaren Pol-UVs der übernommenen Esse werden ausdrücklich metrisch projiziert. Andere sinnvolle unterschiedliche UV-Werte an derselben Position werden vor jeder Änderung abgewiesen. Eine allgemeine UV-Zusammenführung findet nicht statt.

Zwei neue echte Meshes, `fabrica01_roof_boarding` und `fabrica01_vent_boarding`, bilden geschlossene 26-mm-Holzbretter mit 2-mm-Fugen. Die Unterseite ist nun physische Geometrie. Die echte Rauchöffnung bleibt frei; die erhöhten Deckelbretter schützen nur die darüber liegende Haube. Alle Materialien bleiben einseitig; es gibt keine `doubleSided`-/`cull_disabled`-Umgehung.

## Tatsächliche Prüfungen der aktuellen CI-Variante

| Prüfung | Ergebnis | Versionierter Beleg unter `docs/44_integration/evidence/aeterna_20261129/ci_e1c08d2/` |
| --- | --- | --- |
| Blender 4.3.2 Authoring | 29/29 bestanden, vier echte Unterseitenkontakte und freie Rauchöffnung | `fabrica/build_report.json` |
| Blender-Oberflächenregression | 9/9 bestanden | `fabrica-surface-tests.log` |
| Tatsächliche Binärartefakte | 10/10 bestanden | `fabrica-artifact-tests.log` |
| Neutrale Bilder | Acht echte PNGs, 1100 × 820, CPU-Cycles, 48 Samples, 5500 K, 50 mm, f/11 | `fabrica/build_report.json` |
| Godot 4.7.2 Import/Physik | 558/558; sechs Wege, zehn Abschnitte, echte Wandkontrolle, sieben Dachgruppen, vier Unterseitenkontakte und freier Rauchweg | `fabrica-gate/engine_report.json` |
| Tatsächlicher Engine-Render | 251/251; gl_compatibility/X11/llvmpipe, Außen- und Dachinnenansicht | `fabrica-gate/render_report.json` |
| Sichtprüfung des konkreten Fehlers | Dach außen geschlossen, echte Unterseite sichtbar, Clipping außen/innen jeweils 0; 113 Surfaces bleiben CULL_BACK | `visual_review.json` |
| Neun Einzelimporte | 9/9 bestanden, zusammen 206 Checks; keine individuellen sichtbaren Engine-Render | `fabrica-individual-gates/summary.json` |
| Android, Temperatur/FPS, vollständige visuelle Abnahme | Offen | Keine Messwerte oder Freigaben aus Software-Rendering abgeleitet |

Der tatsächliche Shader trägt SHA-256 `8cad9a6853d7bc49ef7ddcaad5f66fff0a37ec868656039d21fea8aa34cca346`. Die 21 Farbsurfaces werden nach fünf reparierten Importflags wirksam dargestellt; die echte Farb-an/Farb-aus-Pixeldifferenz beträgt 0.00248868312757209. Beide Clippinggrenzen blieben unverändert. Der Referenzrender bei Belichtung 1,0 bleibt als ausdrücklich nicht freigegebene Diagnose erhalten; die neutrale Prüfbühne verwendet 0,30.

## Acht Werkzeuge und beweglicher Blasebalg

Alle acht Werkzeuge besitzen eigene Geometrie sowie `SOCKET_RIGHT_HAND`, `SOCKET_HIP` und `Handle_Grip`. Der Doppelblasebalg besitzt `Handle_Grip`/`Secondary_Grip` und `Fabrica01_Bellows_Pump` mit zwei Rotations- und zwei Morphkanälen zu je 49 Keys. Diese Präsentationsdaten erzeugen keine NPC-Reservierung, Inventartransaktion oder Trefferautorität. Generische Meshkollisionen sind kein Waffen-Sweep-Nachweis.

| Datei unter `reusable_assets/` | Aktueller SHA-256 | Eigene Godot-Checks |
| --- | --- | --- |
| `fabrica01_cold_chisel.glb` | `6aecc2a49c8d2cf250ed4f9383ae2a97dff40bb40b5382b034bd10cfdc37507d` | 16 |
| `fabrica01_cross_peen_hammer.glb` | `26d96c31b1dd0b49193bc9c8f5a9acfdecc3c21e855edc572c9c793c17012253` | 21 |
| `fabrica01_double_bellows.glb` | `548111668549746c11caa5e5da7d20c22f9393d009666e239439b06212944a78` | 50 |
| `fabrica01_hearth_poker.glb` | `af3d12cc7187332133686af37d9ce7a153a49d534eecdc8a04e78dfdac245f8f` | 21 |
| `fabrica01_iron_file.glb` | `a6c218f28a808f424ab81caa2216c829455b4d9ab91e886069e6869fcbfb83cc` | 21 |
| `fabrica01_long_tongs.glb` | `6e026485be1478a66b30c29f2f1e8599e1124ca2959defbeab316f7c88299d45` | 24 |
| `fabrica01_round_punch.glb` | `d651539ac03dbef14479202edeedf34499b95b9c0252fb0e75be5ec616e90de0` | 16 |
| `fabrica01_wooden_mallet.glb` | `b9a40f2043e4f6e1b323bc6f816388892499f31f1977fce5d6113309509babc1` | 16 |
| `fabrica01_work_knife.glb` | `b613a9e2b6c5d07a4a9261abeaf661cca73ffa07091df78e1b80f88045ff8984` | 21 |

Diese neun Hashes wurden gegen ihre eigenen aktuellen CI-Berichte geprüft. Die frühere r3-/r5b-Bytegleichheit gilt ausschließlich für die alten Varianten; deren 188 Einzelchecks wurden nicht übernommen.

## Herkunft und verbleibende Grenzen

Originale IMPERATHEN-Geometrie und eigene prozedurale, photogrammetrie-inspirierte Materialien; keine Scans, privaten Charaktere, Fremdprojekte oder bezahlten Generationen. sRGB-Base-Color, lineare Normal-/ORM-Daten, R=AO/G=Roughness/B=Metallic. Wasser bleibt eine dokumentierte opake mobile Näherung.

Der Lead-Integrator sah die tatsächlichen Außen-/Innen- und Detailbilder. Die konkreten Dach-/Clippingfehler sind geschlossen. Starke regelmäßige Holzmaserung, sichtbare Boden-/Ziegelwiederholung und schematische Kanten-/Materialdetails bleiben Befunde; Gate 19 bleibt **open**. LOD, mobile Kollisionskosten, Welt-/Smart-Object-Anbindung, historische Detailfreigabe und Android-Geräteabnahme bleiben ebenfalls offen.

## Historische Varianten und erhaltene Fehler

Der frühere lokale r6b-GLB `6f8b924a9814571f87da5fa6a3c71729fdd5d5a49083256c8685eb9a00282b0f` bleibt mit seinem eigenen 558-Checks-Headless-Nachweis historisch gesichert; sein sichtbares Gate16 war offen. Der neue CI-Haupt-GLB ist ein anderer Export derselben stabilen Asset-ID. Sein Renderergebnis wird nicht rückwirkend übertragen.

Die alten Haupt-GLBs `c7fe965308a3c0a5e478fa2be049918d055d5262067192e441e7348340c814c5` und `3b84a1b61fee7a4f2a9e5f9d9867ca2faac334ec3b721b435efd59aeb2e587e2` teilen alle 63.302 orientierten Position-Dreiecke und sind **withdrawn_visual_roof_defect**. Alte Prüfzahlen bleiben historische Beobachtungen. Das damalige C7-Gate16 war offen; CI3b84 bestand seine früheren Funktionsprüfungen, scheiterte aber an der tatsächlichen Sichtprüfung.

Der alte redundante Herd-Pol, der r6-Prozessabbruch mit Exit137 und der spätere CI16-Belichtungsfehler bleiben dokumentiert. Eine Ursache des externen Prozessabbruchs wurde nicht gesichert. Keine alten Modelle, Fehlerbilder, Logs oder Prüfungen wurden durch die aktuelle Dokumentation überschrieben.

## Nächster konkreter Produktionsabschnitt

Gezielte Materialveredelung der beobachteten Wiederholungen und Kanten-/Oberflächendetails auf einer neuen isolierten Kopie; anschließend dieselben technischen und sichtbaren Gates erneut auf dem neuen Hash prüfen. Die aktuelle Assetfamilie ist ein belegter Produktionskandidat und keine finale Android-Spielauslieferung.
