# Fabrica01 – Produktionsrevision 3, Lauf r6b

Stand: 29.11.2026. Eigenständige Schmiedewerkstatt, keine Ersetzung bestehender Weltgebäude. Dieser Lauf behebt den realen Dachbefund aus dem CI-Render und ergänzt die tatsächlich erforderliche Holzunterseite. Android-, historische und allgemeine visuelle AAA-Abnahme bleiben offen.

## Tatsächlich gespeicherter Produktionsstand

Alle Ausgaben liegen vollständig unter `artifacts/fabrica01_r6b/`. Dieser Ordner wird nach Abschluss nicht verändert. Acht CPU-Cycles-Bilder, Texturen, neun eigenständige GLBs, Haupt-GLB, editierbare Blenderdatei, Buildbericht, Enginevertrag und SHA256SUMS sind tatsächlich vorhanden.

| Datei | SHA-256 |
| --- | --- |
| `valdora_fabrica_01.glb` | `6f8b924a9814571f87da5fa6a3c71729fdd5d5a49083256c8685eb9a00282b0f` |
| `valdora_fabrica_01.blend` | `862f4cc6a5544fadac20357c4a83873e68c6c840b50b21a03c6666694a1659c3` |

Tatsächlicher Haupt-GLB: **67,267 Dreiecke, 82 Meshes, 113 Surfaces, 24 Materialien**, 24,344,064 Byte. Der maschinenlesbare vollständige Nachweis steht in [production_evidence.json](production_evidence.json).

## Ursachenbehebung statt Culling-Ausnahme

Der unveränderte CI0160-GLB hatte 2.132 stark abwärts gerichtete Dreiecke im Hauptdach. Vor dem bisherigen globalen BMesh-recalc waren die 7.720 authored Dachpolygone korrekt ausgerichtet; der Schritt kehrte 3.192 Source-Faces um. Ein Toleranz-Welding mit 1e-7 hatte viele faceweise duplizierte Vertices nicht verbunden. Dadurch behandelte die globale Neuberechnung auch geschlossene Sparren als unzusammenhängende offene Inseln. Die unabhängige Prüfung bestätigte denselben Fehler bereits in der gespeicherten Blendergeometrie.

`surface_orientation.py` verwendet einen exakten Koordinaten-Adjazenzgraphen ausschließlich zur Analyse. Rendervertices und UV-Nähte werden nicht verschweißt. Nur eindeutig geschlossene orientierbare Komponenten erhalten eine über signiertes Volumen belegte Außenrichtung. Offene, nicht-manifold und nicht eindeutig voluminöse Komponenten behalten ihre authored Ausrichtung. Die spätere Maskentessellation führt keine erneute globale Normalenreparatur aus.

Der unabhängige Blender-Gegentest korrigierte am alten Rafter-Mesh 609 widersprüchliche gemeinsame Kanten auf null, bei unveränderten 2.273 Vertices, 1.188 Faces und 1.782 geometrischen Kanten. 441 Faces in 27 geschlossenen Komponenten wurden umgekehrt. Materialien, Original-UVs, eine zusätzlich injizierte UV-Ebene und Corner-Farben blieben pro ursprünglicher Face erhalten. Alle 765 offenen alten Dachkomponenten blieben im Helper unverändert; der neue Build verwendet deren ursprünglich korrekte authored Windung.

16 wiederholte Ecken in bereits degenerierten planaren Pol-UVs der übernommenen Esse werden ausdrücklich metrisch projiziert. Andere sinnvolle unterschiedliche UV-Werte an derselben Position werden vor jeder Änderung abgewiesen. Eine allgemeine UV-Zusammenführung findet nicht statt.

Zwei neue echte Meshes, `fabrica01_roof_boarding` und `fabrica01_vent_boarding`, bilden geschlossene 26-mm-Holzbretter mit 2-mm-Fugen. Die Unterseite ist nun physische Geometrie. Die echte Rauchöffnung bleibt frei; die erhöhten Deckelbretter schützen nur die darüber liegende Haube. Alle Materialien bleiben einseitig; es gibt keine `doubleSided`-/`cull_disabled`-Umgehung.

## Tatsächliche Prüfungen dieses Hashes

| Prüfung | Ergebnis | Beleg |
| --- | --- |
| Blender 4.3.2 Authoring | 29 bestanden, einschließlich vier echter Unterseitenstrahlen und freier Rauchöffnung | `build_report.json` |
| Oberflächenregression in Blender | Neun bestanden: offene Schale/UVs unverändert, geschlossene invertierte Teile, berührende und nicht-manifold Teile, UV-Ablehnung, begrenzte Polprojektion | `artifacts/fabrica01_roof_diagnosis/orientation_tests3.log` |
| Tatsächliche Binärartefakte | Zehn bestanden, einschließlich echter GLB-Positions-/Index-Außenrichtung | `artifacts/fabrica01_r6b_tests.log` |
| Alte Dachprobe | Unveränderte CI0160-Datei erwartungsgemäß abgewiesen | `old_roof_negative_regression.json` |
| Unabhängiger Technical-Art-Gegentest | Geometrie-/UV-/Corner-/Marker-Schutz bestanden | `artifacts/technical_art/orientation_fix_independent.json` |
| Neutrale Bilder | Acht echte PNGs, 1100 × 820, CPU-Cycles, 48 Samples, 5500 K, 50 mm, f/11 | Buildbericht und PNG-Hashes |
| Godot und tatsächlicher Engine-Render | Neuer exakter r6b-Gate ausstehend; alte Ergebnisse werden nicht übertragen | Separater Engine-Lauf erforderlich |
| Android, Temperatur/FPS, vollständige visuelle Abnahme | Offen | Keine erfundenen Messwerte oder Freigaben |

## Acht Werkzeuge und beweglicher Blasebalg

Alle acht Werkzeuge bleiben echte eigenständige Geometrien mit `SOCKET_RIGHT_HAND`, `SOCKET_HIP` und `Handle_Grip`. Der zusätzliche Doppelblasebalg enthält einen gemeinsamen Clip mit zwei Rotation- und zwei Morphkanälen. Marker übertragen keine Besitz- oder Inventarautorität.

| Datei unter `reusable_assets/` | SHA-256 dieses Laufs |
| --- | --- |
| `fabrica01_cold_chisel.glb` | `6aecc2a49c8d2cf250ed4f9383ae2a97dff40bb40b5382b034bd10cfdc37507d` |
| `fabrica01_cross_peen_hammer.glb` | `26d96c31b1dd0b49193bc9c8f5a9acfdecc3c21e855edc572c9c793c17012253` |
| `fabrica01_double_bellows.glb` | `548111668549746c11caa5e5da7d20c22f9393d009666e239439b06212944a78` |
| `fabrica01_hearth_poker.glb` | `af3d12cc7187332133686af37d9ce7a153a49d534eecdc8a04e78dfdac245f8f` |
| `fabrica01_iron_file.glb` | `a6c218f28a808f424ab81caa2216c829455b4d9ab91e886069e6869fcbfb83cc` |
| `fabrica01_long_tongs.glb` | `6e026485be1478a66b30c29f2f1e8599e1124ca2959defbeab316f7c88299d45` |
| `fabrica01_round_punch.glb` | `d651539ac03dbef14479202edeedf34499b95b9c0252fb0e75be5ec616e90de0` |
| `fabrica01_wooden_mallet.glb` | `b9a40f2043e4f6e1b323bc6f816388892499f31f1977fce5d6113309509babc1` |
| `fabrica01_work_knife.glb` | `b613a9e2b6c5d07a4a9261abeaf661cca73ffa07091df78e1b80f88045ff8984` |

Die historische Bytegleichheit der r3-/r5b-Einzelexporte gilt nur für diese alten Läufe. Der neue Normalenpfad kann neue Bytes erzeugen; jeder Einzelexport braucht seinen eigenen aktuellen Enginebeleg.

## Herkunft und verbleibende Grenzen

Originale IMPERATHEN-Geometrie und eigene prozedurale, photogrammetrie-inspirierte Materialien; keine Scans, privaten Charaktere, fremden Projektmodelle oder bezahlten Generationen. sRGB-Base-Color und lineare Normal-/ORM-Daten, R=AO/G=Roughness/B=Metallic. Das Wasser bleibt eine dokumentierte opake mobile Näherung.

LOD, mobile Kollisionsoptimierung, WorldModel-/Smart-Object-Anbindung, historische Detailprüfung, Android-Geräte-/Thermalprüfung und vollständige visuelle AAA-Abnahme bleiben getrennte offene Gates. Die reale Gebäudegeometrie ersetzt keine bereits platzierte Weltinstanz.

## Zurückgezogene historische Varianten und erhaltene Fehler

`c7fe965308a3c0a5e478fa2be049918d055d5262067192e441e7348340c814c5` und CI0160 `3b84a1b61fee7a4f2a9e5f9d9867ca2faac334ec3b721b435efd59aeb2e587e2` teilen alle 63.302 orientierten Position-Dreiecke. Beide sind **withdrawn_visual_roof_defect**. Ihre damaligen Engine-/Renderzählungen bleiben historische Beobachtungen, keine aktuelle Dachfreigabe. Die alte C7-Gate16-Stufe war offen; der technische CI3b84-Render bestand seine Funktionsprüfungen, während die tatsächliche Sichtprüfung scheiterte.

Der erste r6-Preflight traf den zuvor beiläufig bereinigten redundanten Herd-Pol. Der nachfolgende vollständige r6-Cycleslauf endete mit Exit137; die Ursache ist aus diesem Log nicht gesichert. Beide Fehlerstände bleiben erhalten. Der neue r6b-Lauf ist vollständig abgeschlossen. Alte Originale, Bilder, Logs und Testresultate wurden nicht überschrieben.

## Nächster konkreter Schritt

Exakt diesen r6b-GLB mit dem neuen Enginevertrag auf äußere Dachrichtung, konsistente Kanten, echte Innenstrahlen, offene Rauchführung, alle sechs CharacterCore-Wege und den tatsächlichen sichtbaren Engine-Render prüfen. Erst danach den neuen Primärhash im 20-Stufen-Register und die dauerhaften Lieferlinks verankern.
