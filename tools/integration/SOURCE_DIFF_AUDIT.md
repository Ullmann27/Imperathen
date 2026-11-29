# Geänderter Quellcode: Sandboxaudit und tatsächliche Engine-Grenzen

Der Auditor untersucht den realen Diff zwischen einem vorhandenen Git-Basiscommit und dem Arbeitsverzeichnis, einschließlich vorgemerkter Änderungen und nicht ignorierter neuer Dateien. Gelöschte Dateien und andere Dateitypen werden nicht als ausführbarer Quellcode geprüft. Der Produktionsindex, Branch und Arbeitsdateien bleiben unverändert. Die Git-Testfixture verwendet ausschließlich ein eigenes temporäres Repository innerhalb des Workspace.

## Reproduzierbarer Aufruf

Im IMPERATHEN-Checkout zunächst native Schnittstellen aus genau dem verwendeten Godot-Prozess auslesen. Das Ausgabeziel muss neu sein; ältere Nachweise werden nicht überschrieben:

```sh
mkdir -p artifacts/source-audit/native_api
godot --headless --script tools/integration/dump_godot_contracts.gd -- --output "$PWD/artifacts/source-audit/native_api/native_contracts.json"
IMPERATHEN_NATIVE_CONTRACTS="$PWD/artifacts/source-audit/native_api/native_contracts.json" PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tools/integration/tests -p test_changed_source_audit.py -v
python3 tools/integration/audit_changed_sources.py --base f1c8bff0f3c821a9c0c3f461efa5289e6a6a3f01 --engine-api artifacts/source-audit/native_api/native_contracts.json --report artifacts/source-audit/current_diff.json
```

Die ClassDB-Datei enthält die vollständige Engineversion und den SHA-256 des tatsächlich ausgeführten Generators. Die native Klassenliste umfasst auch die skriptseitig sichtbaren Methoden, die im GDExtension-API-Export fehlen können. Ohne diese Datei behauptet der Auditor keine vollständig geprüfte native Vererbung.

## Geprüfter Umfang

- Python wird mit `ast.parse` und `compile` tatsächlich geparst und kompiliert; Anwendungscode wird dabei nicht ausgeführt. Ausführbare leere `pass`-Blöcke, Ellipsis-/Docstring-Ersatzkörper und explizite nicht implementierte Funktionen werden zurückgewiesen.
- GDScript-Funktionen, deren vollständiger Text gegenüber der Basis neu oder verändert ist, benötigen explizite Parameter- und Rückgabetypen. Unveränderte alte Signaturen werden nicht als neue Fehler bezeichnet. Stringliterale und Kommentare werden bei der Tokenprüfung getrennt behandelt.
- Unfertigkeitsmarker in Kommentaren, echte leere GDScriptkörper und erfasste Godot-3-/veraltete APIs führen zu Fehlerbefunden. Wörter innerhalb echter Stringdaten allein gelten nicht als ausführbare Platzhalter.
- CharacterCore-, EquipmentComponent- und Melee-Verträge stammen aus den tatsächlichen Quelldateien. Statische Signale und Methoden sowie tatsächliche TSCN-Knoten und Vererbungen werden dagegen geprüft. `StringName`-Literale wie `&"rig_bound"` werden berücksichtigt.
- Hashes aller geprüften Quellen und gelesenen Verträge sichern den untersuchten Stand. Eine Änderung während der Prüfung verhindert ein bestandenes Ergebnis.

## Aussagegrenzen

`passed=true` bedeutet ausschließlich: innerhalb dieses ausdrücklich begrenzten statischen Audits wurde kein Fehler gefunden und die gelesenen Dateien blieben unverändert. Es ist **keine Freigabe ungültigen GDScripts**, kein erfolgreicher Godot-Compile und keine Laufzeitabnahme. Der Bericht trägt deshalb `godot_compilation=NOT_PERFORMED_BY_THIS_AUDIT` und zählt ungelöste Referenzen separat.

Verschachtelte Klassen/Funktionen werden bewusst nicht zu einem zweiten GDScript-Compiler ausgebaut: ihre Receiver bleiben `unresolved`, einschließlich lokal typisierter Receiver. Äußere Felder oder Aliase dürfen darin keine Beweise liefern. Umgekehrt können ausschließlich innen deklarierte Member keine äußeren Mitglieder belegen. Die negativen Fixtures prüfen beide Richtungen; zusätzlich hat ein unabhängiger tatsächlicher Godot-Parserlauf den ungültigen äußeren Feldzugriff aus einer inneren Klasse abgelehnt.

Dynamische Signale, dynamische NodePaths, importierte GLB-Unterbäume und mehrdeutige Szenenherkunft bleiben ausdrücklich ungelöst. Ein Name in einem Quellvertrag garantiert weder eine vorhandene Liveinstanz noch einen gültigen Lebenszyklus. Der Auditor prüft keine vollständige Typinferenz, Aufrufargumente, Ausführungspfade, physikalischen Kontakte oder Rendering.

Neue beziehungsweise geänderte GDScripts müssen zusätzlich im realen passenden Godot-Prozess geladen/kompiliert und durch die betreffenden Ressourcen-, Physik- und Renderprüfungen geprüft werden. Für die aktuelle Produktionsfamilie dienen die separaten Vertexfarben- und Gebäude-Gates diesem Nachweis. Headlessprüfungen ersetzen weder GPU- noch Android-Tests.
