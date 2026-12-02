# IMPERATHEN – Figuren-Referenzprobe zur späten Republik

Basis `24cfc87692d5a8a657a8ac0d8fb824b646a3d780` ([Draft #253](https://github.com/Ullmann27/Imperathen/pull/253)). **Isolierte Sichtprobe. Nicht als neue I-00-Fassung, Motion-Freigabe oder APK verwenden.**

## Inhalt und Grenzen

- `RP58_Legionary`: abgeleitet vom vorhandenen Frontier-Legionär. Separate interpretierte Kettenrüstung, bronzener Helm, ovaler Schild und ein separates Schwertrequisit am rechten Handknochen. Vier modellierte, fest geschlossene Finger folgen `Hand_R`. Das ist eine sichtbare Griffpose, kein einzeln bewegliches Finger-Rig und keine Greifkontakt-Abnahme im Kampf. Export enthält weiterhin das 15-Knochen-Rig und die 11 Quellclips.
- `RP58_Caesar`: abgeleitete, unveröffentlichte Figureninterpretation mit geändertem Kopf, separater auf den Schädel projizierter Kurzhaarform, Wollmantel und Fibel. Die vorhandene `I-00.i00_caesar`-Sprachaufnahme und ihre originale Visemespur treiben im Godot-Bild die vorhandene Kiefer-Morphform. Keine historische Porträtfreigabe.
- Sextus und Vibius werden über die echten Bewohner-IDs aus einer temporären WorldModel-Partie gewählt. Sie verwenden die beiden vorhandenen, hashgeprüften Meshy-Rigfamilien. Es werden nur für diese Aufnahme Kamera und Aufstellung gewählt. Die vorhandene Sextus-Textzeile aus I-04 ist als Textprobe ausgewiesen. `I01_B_SEXTUS` wird nicht verwendet, weil es Silvanus ist, der dort über Sextus spricht. Kein Ersatzsprecher. Der Arbeitsclip ist kein gemessener Hammer-Amboss-Kontakt.
- Die neu erzeugten GLBs und die editierbaren `.blend`-Dateien bleiben lokale Review-Artefakte. Das Asset-Verzeichnis liegt unter `prototype/tests/` und ist damit in allen drei bestehenden Exportprofilen ausgeschlossen. Es ist opt-in. Kampagnenpfade, Originalmodelle, Kämpfe, Speicherstände, Staging-Pins, Exportprofile und echte Provider-Exporte werden nicht verändert. Keine Formationsvervielfältigung oder Serienproduktion vor der Sichtprüfung.

## Reproduktion in einer isolierten, vorbereiteten Arbeitskopie

Es gelten die bestehenden Asset-, Lizenz- und CharacterCore-Verträge. Vorbereitete Spielressourcen und die beiden Originalfamilien werden unverändert mit den vorhandenen Projektwerkzeugen gestaged. Für die Dorfregression nutzt die Arbeitskopie außerdem `tools/integration/prepare_local_workplaces.py` mit dem vorhandenen verifizierten Werkstattpaket. Die folgenden Befehle setzen Godot 4.7.2, Blender 4.3.2, die vorhandene Python-3-Umgebung, den Xorg-Dummy-Treiber und FFmpeg voraus.

```sh
python3 tools/characters/stage_owner_runtime.py --archive /existing-parent/sextus-runtime.zip --report /existing-parent/sextus-stage.json
python3 tools/characters/stage_owner_runtime.py --family vibius --archive /existing-parent/vibius-runtime.zip --report /existing-parent/vibius-stage.json
blender -b -t 4 --python-exit-code 1 -P tools/characters/build_republic_reference.py -- --output /existing-parent/republic-candidate
mkdir -p prototype/tests/republic_reference_assets
cp /existing-parent/republic-candidate/RP58_*.glb prototype/tests/republic_reference_assets/
godot --headless --path prototype --import
IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --fixed-fps 60 --script res://tests/republic_reference_test.gd
python3 tools/characters/capture_republic_reference.py --output /existing-parent/republic-review
```

Für die manuellen Godot-Aufrufe je Lauf leere `XDG_DATA_HOME`, `XDG_CONFIG_HOME` und `XDG_CACHE_HOME` setzen. Der Capture-Wrapper isoliert diese Verzeichnisse und seinen grafischen Server selbst. Der Capture-Wrapper verlangt ein neues Ausgabeziel und verschiebt die Dateien erst nach vollständig bestandenem Lauf an den endgültigen Ort. Beide GLB-Hashes und die gebundenen Audio-/Viseme-Hashes stehen in der Framebuffer-Quittung. Die MP4 wird aus der echten Godot-Movie-Aufzeichnung erzeugt, nicht aus Referenzbildern oder einer KI-Vorschau. Der Blender-Receipt enthält Eingabe- und Ausgabedateiprüfsummen. Eine fehlende GLB lässt den Test scheitern, statt mit dem alten Modell unbemerkt grün zu bleiben. Auch ein falscher Sprecher, eine veränderte Aufnahme oder eine veränderte Phonemdatei werden abgelehnt. Der native Test prüft die Belegung der tatsächlichen importierten Gewichte von Griff und Fingern.

## Abnahme vor der nächsten Phase

- Am Fold7 prüfen: Ganzkörper und Hände des Legionärs, Materialwirkung und Gesicht Caesars, gesprochenen Prologsatz und klare Unterscheidbarkeit zwischen Sextus und Vibius. Prüffragen: Verliert der Griff im Schritt den Kontakt? Sieht das Gesicht überzeugend aus? Sind die Figuren auch ohne eingeblendeten Namen auseinanderzuhalten?
- Erst nach Sichtentscheid: den freigegebenen Typ für die 3.000 sichtbaren Hintergrundfiguren im separaten Film vervielfältigen. Das Filmziel bleibt getrennt von tatsächlichen Godot-Kampfakteuren.
- Parallel verfügbare offene Eingänge: echtes Rokoko-Original, nativer articy Generic Engine Export und ein geprüfter Ausgang für die 45 Android-Gruppen. Keine neuen Modell- oder Stimmenkäufe. Die generische I-00-Besetzung und alle vorhandenen Spielstände bleiben bis zur Freigabe intakt.

Historische Orientierung: [Montefortino-Helm](https://www.metmuseum.org/art/collection/search/684492), [Caesar-Denar](https://collections.mfa.org/objects/162037/denarius-with-head-of-c-julius-caesar-struck-under-m-mett). Beides sind Referenzen, keine exakten Vorlagen für eine volle Rekonstruktion des Jahres 58 v. Chr.
