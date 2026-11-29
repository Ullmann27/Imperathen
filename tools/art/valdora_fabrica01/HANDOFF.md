# Fabrica01 – Produktionsrevision 2, Lauf r5b

Stand: 29.11.2026. Eigenständige Schmiedewerkstatt für das Produktionslager;
kein bereits platziertes Weltgebäude wurde ersetzt. Der technische und
visuelle Gesamtfreigabestatus bleibt getrennt von den einzelnen Prüfergebnissen.

## Verbindliche Artefakte dieses Laufs

Der vollständige Ausgabeordner lautet
`artifacts/fabrica01_r5b/` innerhalb des gemeinsamen IMPERATHEN-Checkouts.
Sämtliche acht Bilder, Texturen, neun wiederverwendbaren GLBs, die editierbare
Blenderdatei, der Haupt-GLB, der Enginevertrag und die Prüfsummen sind dort
tatsächlich erzeugt. Der Build ist abgeschlossen; dieser Ausgabeordner wird
nicht nachträglich verändert.

| Datei | SHA-256 |
| --- | --- |
| `valdora_fabrica_01.glb` | `c7fe965308a3c0a5e478fa2be049918d055d5262067192e441e7348340c814c5` |
| `valdora_fabrica_01.blend` | `ebd454adb5b357013b4bfb31278a23139f4e23ffb1dda5e681abae2a1eaeaa25` |
| `reusable_assets/fabrica01_double_bellows.glb` | `ae8dda56a94c5e9ec758fa3fba5c8e579af31dace5e5199edc992ca60e73558d` |

Der Haupt-GLB enthält tatsächlich **63.302 Dreiecke, 80 Meshes, 111 Surfaces
und 24 Materialien**. Er ist 23.721.684 Byte groß. Die Datei
`production_evidence.json` in diesem Quellordner wird aus den tatsächlichen
Ausgabedateien und Testprotokollen erzeugt; sie enthält die übrigen Hashes,
Quellfingerabdrücke, Farbwerte und Renderdaten.

## Vollständiger Inhalt und gezielte Veredelung

Die eigenständige Werkstatt besitzt zwei echte Türöffnungen, acht echte
Fensteröffnungen, einen freien zentralen Durchgang und ein separates Dach mit
Rauchöffnung. Esse, Holzkohle, Doppelblasebalg, Amboss, Wasserbecken, Werkbank,
Werkzeughalter, Regale, Metallvorräte, Brennholz, Kohlenbehälter, Schleifstein,
Hocker, Schürze, Öllampen, Krüge und kleine Arbeitsgegenstände sind reale
Geometrie. Die konkrete historische Detailabnahme bleibt offen.

Revision 2 ergänzt örtlich begrenzte Ruß-, Hitze-, Feuchtigkeits- und
Gebrauchsspuren als echte lineare Vertexfarben. Drei separate Werkstücke,
eine Abfalllade, Metallreste und kleine räumliche Kohle-/Aschefragmente
verdeutlichen die Arbeitsnutzung. Es wurden keine schwarzen koplanaren
Schmutzflächen angelegt und keine vorhandenen Laufwege mit Dekoration belegt.

Die Werkbank-UVs wurden gezielt an die Faserrichtung der verwendeten
Materialkarte angepasst. Tatsächlich gemessene Tangenten weisen bei Beinen,
Längsplanken und Längsstrebe eine Achsenübereinstimmung von 1,0 auf. Ein
zusätzlicher Test prüft die exportierten GLB-Tangenten an den tatsächlichen
Dreieckszentren von Beinen und Tischfläche.

Alle Oberflächen sind eigene prozedurale, photogrammetrie-inspirierte
Nachbildungen. Es wurden keine Photogrammetriescans, privaten Charaktere,
fremden Spielassets oder kostenpflichtigen Generationen verwendet. Basiskarten
sind sRGB, Normal-/ORM-Daten linear; ORM verwendet R=AO, G=Roughness,
B=Metallic. Die Oberflächen-AO bleibt eine gekennzeichnete Näherung und wird
nicht zusätzlich in die Albedo multipliziert.

## Wiederverwendbare Werkzeuge

Alle acht Werkzeuge sind eigenständige GLB-Dateien. Der Einzelexport richtet
den vorhandenen Griffrahmen lokal aus und stellt anschließend die ursprüngliche
Gebäudeplatzierung wieder her. Jeder Export besitzt genau einen
`SOCKET_RIGHT_HAND`, `SOCKET_HIP` und `Handle_Grip`; die Hauptgriffe teilen
denselben lokalen Rahmen. Besitz, Inventar und Smart-Object-Reservierungen
werden dadurch nicht an einer neuen Stelle autorisiert.

| Datei unter `reusable_assets/` | SHA-256 |
| --- | --- |
| `fabrica01_cross_peen_hammer.glb` | `b1f742bc8668a97c8a267d7957d226f514403a783c503d5965017b06218c73cc` |
| `fabrica01_wooden_mallet.glb` | `e10b41a521fce117274c99e9a1f66c578fa5713906ed7680949ced3b7e6487a7` |
| `fabrica01_long_tongs.glb` | `c62c340caf0d66c19fb9c57cec0c333616ffa8aeeb4a616012f1757d53d94216` |
| `fabrica01_cold_chisel.glb` | `980f01655c57f4d8b55b0e94acfd8bbe856db84ed9f8ff91dea3f5abe2c913d2` |
| `fabrica01_round_punch.glb` | `4b53a7ec7cebd185704d3d560c454607612f93ea529ddf75c643572baa745f15` |
| `fabrica01_iron_file.glb` | `c1635e4f4ff82af8c90781b817a94f271bcef00e53a5b53bd640d3076b1434c3` |
| `fabrica01_hearth_poker.glb` | `8bd14026bef7b85d28070b26f70c82e43ee245e5598266f60ac31e2e5e1f893e` |
| `fabrica01_work_knife.glb` | `7da8ae76ee5eff4ade66fcce2c1c51de44338853ff1a4415e0487b1e346ba211` |

Diese acht Dateien und der zusätzliche animierte Blasebalg sind nach ihren
tatsächlichen SHA-256-Werten bytegleich zu den früher gesicherten
r3-Einzelexporten. Für den Hauptgebäude-GLB wird eine Byteidentität zwischen
verschiedenen Builds ausdrücklich nicht behauptet.

## Tatsächlich ausgeführte Prüfungen

| Stufe | Ergebnis dieses r5b-Laufs | Nachweis |
| --- | --- | --- |
| Blender 4.3.2: Geometrie, Tangenten, Sockets, Bodenlagen, Blasebalg | 24 Prüfungen bestanden | `build_report.json`, `artifacts/fabrica01_r5b.log` |
| Tatsächliche glTF-Farbwerte | Elf verlangte Meshes mit gültigem, variierendem `COLOR_0` | `exported_vertex_colors` im Buildbericht |
| Eigenständige Artefaktprüfung | Neun Tests bestanden; keine Fehler | `artifacts/fabrica01_r5b_tests2.log` |
| Blasebalgbewegung | Zwei echte Shape Keys, zwei Gelenkrotationen, gemeinsamer Clip; maximale gemessene Verformung je 0,252442694 m | Authoring-Prüfung und tatsächliche GLB-Animationskanäle |
| Neutrale technische Render | Acht tatsächlich gespeicherte PNGs, 1100 × 820, CPU-Cycles, je 48 Samples, 5500 K, 50 mm, f/11 | Renderdateien und SHA-256 im Buildbericht |
| Godot 4.7.2 auf exakt `c7fe9653…` | 548 Prüfungen bestanden; sechs Wege mit zehn Abschnitten und Wand-Negativkontrolle | `artifacts/engine_qa/fabrica01_r5b_fixed/summary.json` und `engine_report.json` |
| Neun eigenständige GLBs separat in Godot 4.7.2 | Neun von neun Gates bestanden, insgesamt 188 Checks | `artifacts/technical_art/fabrica01_individual_gates/aggregate.json` |
| Android, Temperatur, Laufzeit/FPS | Nicht geprüft | Keine Messwerte behauptet |
| Vollständige visuelle AAA-Abnahme | Offen | Technische Einzelprüfungen ersetzen diese Abnahme nicht |

Der Lead-Integrator hat die beiden neuen Detailbilder tatsächlich angesehen.
Die konkret beanstandete Werkbank-Faserrichtung und der zu weite
Detailausschnitt der heißen Zone sind damit in diesem Render geschlossen.
Die Regelmäßigkeit weiterer Materialien und Faserrichtungen anderer
Einrichtungsstücke sind mögliche spätere Polish-Aufgaben; dieser Stand erhält
daraus keine allgemeine AAA-Freigabe.

Die acht Ansichten heißen `fabrica01_front.png`, `fabrica01_rear.png`,
`fabrica01_side.png`, `fabrica01_three_quarter.png`, `fabrica01_cutaway.png`,
`fabrica01_rear_cutaway.png`, `fabrica01_hot_work_detail.png` und
`fabrica01_workbench_detail.png`. Die Detailkamera belegt gemessen 94,34 % der
Bildhöhe mit ihren Fokusobjekten. Beschnittene Kontextkopien beeinflussen
die Produktionsgeometrie nicht.

## Importbefund und Freigabegrenze

Der verlorene r4-Lauf hatte korrekt exportierte Vertexfarben, die Godot 4.7.2
bei fünf ersten/einzelnen Surfaces nicht als Albedo aktivierte. Die Ursache
ist am offiziellen Godot-Quellcode und am Fix #122315 überprüft; Quellen und
Konsequenzen stehen in der README. Der gemeinsame produktive Importadapter
und seine realen Positiv-/Negativprüfungen liegen bei der Engine-Integration.
Eine lediglich für den Test veränderte Materialeinstellung genügt nicht.

Die sechs Wege werden mit vorhandener CharacterCore-Kapsel und tatsächlichen
Kollisionen aus allen importierten Meshes geprüft. Der Wand-Negativtest muss
Bewegung tatsächlich stoppen. Historische 426/426-Prüfungen des r3-GLBs und
andere CI-GLB-Hashes sind kein Ersatz für den aktuellen Kandidaten.

Der neue r5b-Gate hat auf genau `c7fe9653…` tatsächlich **548 von 548
Prüfungen bestanden**. Alle elf verlangten Meshes und 21 tatsächlichen
Farb-Surfaces wurden geprüft. Der produktive Adapter korrigierte fünf
Importflags mit zwei Materialkopien und bewahrte Texturen sowie gemeinsame
Originalmaterialien. Alle zehn Abschnitte der sechs Wege wurden erreicht.
An der Wand betrug der zurückgelegte Weg 0,303764343 m; die tatsächliche
Geschwindigkeit fiel auf 0 m/s. Quelldateien, GLB und Wegvertrag blieben
während des Engine-Gates unverändert.

Zusätzlich prüfte der unabhängige Technical-Art-Agent alle acht Werkzeug-GLBs
und den animierten Doppelblasebalg in jeweils einem eigenen tatsächlichen
Godot-Generic-Gate. Alle neun Gates bestanden mit insgesamt 188 Checks, ohne
Logwarnungen oder veränderte Asset-/Produktionsquellhashes. Der Blasebalg
bestand 48 dieser Checks. Seine tatsächlichen GLB-Daten enthalten einen Clip
`Fabrica01_Bellows_Pump` mit vier Kanälen zu je 49 Keys: zwei Rotationen und
zwei `Bellows_Open`-Morphgewichte. Das ist ein Nachweis der separaten Datei
und ihrer gespeicherten Animation, keine Behauptung einer bereits angebundenen
NPC-Interaktion. Die Hashbindungen sind ebenfalls in der Produktions-Evidenz
erfasst.

Der Engine-Gate lief headless. Er bestätigt keinen GPU-Render, keine
Shader-Bildwirkung auf dem Gerät und keine Android-Performance. Die bestehende
AnimationNodeBlendSpace2D-Warnung über unbenannte Blendpunkte ist im Protokoll
sichtbar und wurde nicht entfernt. Ein erster neuer Engine-Testlauf mit dem
nicht vorhandenen `Color.is_finite` blieb als Fehlernachweis erhalten; der
vollständige Folgelauf verwendet die tatsächliche komponentenweise
`is_finite`-Prüfung.

## Wiederherstellung und erhaltene Fehlernachweise

Gesicherte Ausgangsrevision:
`477126320e31547992f757bbb0515077ccf6ee2a`. Die nicht eingecheckte erste
r4-Veredelung ging bei einem vollständigen Ausführungsumgebungsreset verloren.
Die neue Revision 2 wurde auf dem wiederhergestellten r3-Quellstand aufgebaut;
alle Ergebnisse wurden neu erzeugt und gemessen.

- `fabrica01_r5_preflight.log`: GLB-Prüfer verwechselte Node-IDs und Meshdaten-Namen; korrigiert durch tatsächliche Node→Mesh-Referenzen.
- `fabrica01_r5_preflight2.log`: technischer Prüflauf bestand, erzeugte aber unnötige Maskentessellation. Die Unterteilung wurde auf ausreichend große Flächen begrenzt; vorhandene Kleinteile wurden nicht reduziert oder entfernt.
- `fabrica01_r5.log`: zusätzliche Detailkamera-Prüfung erkannte eine zu lockere Perspektivzentrierung. Korrigiert durch echte perspektivische Zentrierintervalle bei unverändertem Bildbelegungs-Grenzwert.
- `fabrica01_r5b_tests.log`: nach reduzierter Tessellation enthielt der mittlere Höhenbereich keine einzelnen Beinvertices. Der Test misst nun die tatsächlichen Dreieckszentren und deren Tangenten, weiterhin mit mindestens 0,97 Achsenübereinstimmung.
- `fabrica01_r5b_tests2.log`: korrigierter unabhängiger Artefakttest, neun von neun bestanden.

Fehlgeschlagene Protokolle wurden nicht gelöscht und frühere Ausgabeordner
nicht überschrieben. Die Quellen und Artefakte dieses Laufs enthalten keine
privaten Drive-Manifeste oder Modelle eines anderen Projekts.

## Nächster konkreter Schritt

Der produktive Importadapter und sein echter vollständiger Folgelauf sind
jetzt anhand des oben genannten GLB-Hashes in `production_evidence.json`
verankert. Als nächste technische Prüfung steht der separate GPU-Farbtoggle-
und Shader-Render in CI an. Danach bleiben die gesonderte Android-Prüfung,
LOD-/Kollisionsoptimierung und die spätere autoritative Gameplay-Anbindung.
Weitere Geometrieänderungen gehören in eine neue nachvollziehbare Ausgaberevision.
