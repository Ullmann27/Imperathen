# glTF COLOR_0: produktiver Importadapter für Godot 4.7.2

Die tatsächliche Godot-4.7.2-Importprobe zeigte vorhandene `COLOR_0`-Arrays, deren Material sie bei Einzel-/erster Surface nicht als Albedo verwendete. Das entspricht der bestätigten Importerregression [Godot #120625](https://github.com/godotengine/godot/issues/120625) und dem Upstreamfix [#122315](https://github.com/godotengine/godot/pull/122315). Der Fix wurde laut Maintainer auch für 4.7.3 übernommen; diese Produktion behält die tatsächlich eingesetzte 4.7.2 bei.

`prototype/scripts/visuals/gltf_vertex_colors.gd` ist die gemeinsame produktive Policy. Sie prüft reale Mesh-Surface-Farbarrays, Anzahl und endliche normalisierte Werte. Nur farbführende Surfaces mit `BaseMaterial3D` werden behandelt. Benötigte Materialkopien behalten Texturen, PBR-Faktoren und sonstige Eigenschaften; gemeinsam verwendete Originalmaterialien bleiben unverändert. Unkolorierte Surfaces behalten ihre aktiven Materialien. Eine globale Materialüberschreibung wird bei gemischten Surfaces in gleichwertige einzelne Overrides überführt. Vor einem Fehler findet keine Teilmutation statt. Wiederholte Anwendung erzeugt keine weiteren Kopien.

glTF-Farben werden linear multipliziert: `vertex_color_use_as_albedo=true`, `vertex_color_is_srgb=false`. Der Namenssuffix `-vcol` ist hierfür ungeeignet, weil er zusätzlich eine sRGB-Interpretation auslösen kann.

## Tatsächlicher Produktionsanschluss

Für eine regulär importierte GLB-/glTF-Datei in Godots Importoption **Import Script / Path** `res://import/gltf_vertex_color_post_import.gd` auswählen und reimportieren. Der Anschluss verwendet die dokumentierte Option [`import_script/path`](https://docs.godotengine.org/en/stable/classes/class_resourceimporterscene.html). Er wird gezielt pro geeigneter Datei aktiviert und ersetzt keine bestehenden Importskripte ungeprüft. Ein bereits vorhandener Importadapter kann dieselbe Policy aufrufen.

Bei dynamischem `GLTFDocument`-Import wird `apply_to_scene` nach `generate_scene` und vor Veröffentlichung der Szene aufgerufen. Der Gebäude- und Renderprüfstand verwenden genau diese Produktionsimplementierung. Fehler verhindern die Annahme der Szene. Der Shader `valdora_prop_mobile.gdshader` bietet eine separate standardmäßig deaktivierte `use_vertex_color`-Option; der Renderprüfstand übernimmt die verifizierte Materialeinstellung. Ein bestandener Headlessimport ist kein Shader-Rendernachweis.

## Echte Regression

```sh
python3 tools/art/valdora_taberna01/run_vertex_color_gate.py --godot godot --output artifacts/vertex-color-gate/new-run
```

Der Runner kopiert nur die drei tatsächlichen Produktions-/Prüfskripte in ein isoliertes Godot-Projekt und erhält Quellhashes. Native Ressourcen prüfen unter anderem geteilte Materialien, unkolorierte Surfaces, Texturreferenzen, PBR-Faktoren, Global-Overrides, lineare Farben, Idempotenz und atomaren Abbruch. Anschließend wird eine echte GLB exportiert, zunächst ohne Hook importiert, die echte Importkonfiguration mit `ConfigFile` angepasst und erneut durch den Editor importiert. Der resultierende `PackedScene` muss die real ausgeführte Postimport-Metadatenquittung und die korrigierten Materialflags enthalten. Die GLB selbst bleibt nach SHA-256 unverändert.

Der erste vollständige Lauf auf `4.7.2.stable.official.ed1daf0bf` bestand 48 tatsächliche Assertions. Die Rohprobe zeigte auf beiden farbführenden Einzelmeshes `use_as_albedo=false`, danach `true`; das gemeinsame unkolorierte Mesh blieb `false`. Die separate GPU- und Android-Abnahme ist damit weiterhin offen.

## Gebäude-Vertrag

`engine_contract.json` kann `required_vertex_color_meshes` mit eindeutigen tatsächlichen Objektnamen enthalten. Das Engine-Gate fordert deren Existenz, reale Farbstreams, korrekte lineare Materialflags und eine tatsächlich variable nichtweiße Maske je Gesamtmesh. Absichtlich saubere Teil-Surfaces müssen nicht künstlich eingefärbt werden.

Die exakte Materialzahl im Bauvertrag beschreibt die importierten Quellmaterialien **vor** der Erzeugung notwendiger konservativer Varianten. Der Report nennt getrennt `source_materials` und `effective_material_variants`; jede effektive Variante durchläuft weiterhin die vollständigen PBR-/ORM-Prüfungen. Diese Materialkopien verändern weder Geometrie noch Dreiecks-/Surfacezahlen oder Kollisionen.
