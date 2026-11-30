# AETERNA Evolution: reproduzierte Laufzeiteingänge

Alle hier aufgeführten Asset-Werkzeuge wurden unverändert aus Quellbasis
`bd4b711560ca798d6163f2f30682d41ebef2606a` ausgeführt. Es handelt sich um die
Materialisierung vorhandener Produktion, nicht um neu erfundene Modelle oder
eine neue grafische Freigabe. Der Integrationsagent koordiniert separat den
nativen Godot-Import und die visuelle Laufzeitprüfung.

## Tatsächlich bereitgestellte Ressourcen

| Familie | Laufzeitdateien | Herkunft / Prüfung |
|---|---|---|
| Originaljugend, retargetiert | `prototype/assets/characters/hero_meshy_italia_0.glb` bis `_3.glb` | Originalarchiv, dann bestehender ACCAD-Retarget; 35 Gelenke, 19 Clips pro LOD. |
| Zivile Jugend | `prototype/assets/characters/hero_meshy_italia_civil_0.glb` bis `_3.glb` | `stage_youth_civil.py` einschließlich Outfit, Retarget, Arms-Cleanup und finaler Bodenanpassung. 35 Gelenke, 19 Clips. |
| Marcus | `prototype/assets/characters/marcus_quality_0.glb` bis `_3.glb` sowie `marcus_eye_calibration.json` | `art/hero_quality/hero.blend` mit vorhandenen Blender 4.3.2 und `build_marcus.py`; 17 Gelenke einschließlich Eye_L/Eye_R, 11 Clips. Vier statische Modellprüfungen bestanden. |
| Frontier | 28 vorhandene GLBs, 55.795.920 Bytes | Alle ursprünglichen Dateien byteweise gegen ihren Gitblob in HEAD geprüft. Kein Ersatz durch Fallbacks materialisiert. |
| Sextus, Vibius | je vier Laufzeit-LODs | Bestehendes `stage_owner_runtime.py`, je 11 Clips. Archiv- und Familienvertrag bestanden. |
| Meshy-Bestandsfamilien | 19 Familien, 49 GLBs, 265.138.964 Bytes | Bestehendes `stage_rendered_runtime.py`, gepinnte vier Produktionsarchive, vollständige Größen-/Hashprüfung. |

Die zwölf Jugend-/Zivil-/Marcus-GLBs umfassen zusammen 53.349.012 Bytes.
Einzelgrößen, SHA-256, Gelenkzahlen, Clips, Dreiecke und statische Prüfergebnisse
stehen in `asset-materialization.json`. Die einzelnen Besitzer-/Meshy- und
Frontierquittungen liegen daneben. Keine dieser Quittungen behauptet eine
Android- oder visuelle Bewegungsabnahme.

## Reproduktionsquellen

- Originaljugendarchiv: 4.563.165 Bytes,
  SHA-256 `d70e0ba665c16f520d8c859c5c6285a61cbc3375682e21625c3ec70bc1fb47e1`.
  URL/Vertrag aus `docs/28_city_sandbox/original-youth-runtime.json`.
- ACCAD Male2-BVH: 7.242.625 Bytes,
  SHA-256 `f30dc56f8557d4b9f1bd6b8b0c4218c076471de0a9c1a20f3bc4a8b776cc14b1`;
  Quelle `https://accad.ohio-state.edu/sites/accad.osu.edu/files/Male2_bvh.zip`.
- Tatsächlich vorhandener Blender: `/usr/bin/blender`, 4.3.2;
  SHA-256 `0dfe9af0f3e67643ecf15327fa5e14e7315f61d1a81afdcafe76a71b1918e2b4`.
  Es wurde kein Ersatzbinary heruntergeladen. Ein zuvor gescheiterter Versuch,
  offizielle Download-Prüfsummen zu erreichen, ist im Log erhalten.
- Meshy-Archive: bestehendes `docs/20_meshy_assets/FOLD7_RENDERED_ARCHIVES_20261128.json`.

Reproduktion im Projektarbeitsbaum, mit `OPENBLAS_NUM_THREADS=2`,
`OMP_NUM_THREADS=2` und Arbeitsarchiven unter `/home/agent/imperathen-asset-work`:

```bash
python3 -B tools/characters/stage_original_youth.py --archive /home/agent/imperathen-asset-work/imperathen-original-youth-runtime.zip --report artifacts/evolution/assets/original-youth-status.json
python3 -B tools/characters/stage_youth_civil.py --source prototype/assets/characters --accad-archive /home/agent/imperathen-asset-work/accad-male2.zip --work /home/agent/imperathen-asset-work/youth-civil
python3 -B tools/characters/retarget_accad_youth.py --archive /home/agent/imperathen-asset-work/accad-male2.zip --input prototype/assets/characters --output /home/agent/imperathen-asset-work/youth-mocap --report artifacts/evolution/assets/youth-mocap-report.json
/usr/bin/blender -b -t 2 --python-exit-code 1 -P tools/characters/build_marcus.py -- --evidence artifacts/evolution/assets/marcus
python3 -B tools/characters/stage_owner_runtime.py --archive /home/agent/imperathen-asset-work/sextus-runtime.zip --report artifacts/evolution/assets/sextus-stage.json
python3 -B tools/characters/stage_owner_runtime.py --family vibius --archive /home/agent/imperathen-asset-work/vibius-runtime.zip --report artifacts/evolution/assets/vibius-stage.json
python3 -B tools/art/stage_rendered_runtime.py --cache /home/agent/imperathen-asset-work/meshy-rendered --report artifacts/evolution/assets/meshy-recovery.json
```

Die vier retargetierten gerüsteten GLBs wurden anschließend anhand ihrer
Report-SHA-256 geprüft und aus `youth-mocap` an die vorgesehenen
`prototype/assets/characters/hero_meshy_italia_*.glb`-Pfade kopiert; der
Motionsbericht wurde als `prototype/assets/animations/accad_youth_motion.json`
bereitgestellt. Die zivilen Dateien wurden vorher aus der Originalbasis erzeugt.

## Bekannte offene Befunde aus derselben Ausführung

Die Pipeline meldet selbst weitere Skin-Deformationen. Zivil verbleiben nach
den jeweiligen Produktionsschritten bei LOD0/1/2/3 insgesamt 13/29/7/0 große
Kantenabweichungen, maximal 0,1241 m. Beim gerüsteten Retarget sind es
2925/1710/737/140, maximal 0,6887 m. Das Messschema und der tatsächliche
Clipkontext sind vor einer Korrektur oder endgültigen visuellen Bewertung zu
prüfen. Der häufige Status lautet `unresolved_surface_deformation`.
Eine bestandene binäre Rigprüfung schließt diese Fehler ausdrücklich nicht.

Blender meldete fehlende Draco-Kompression und einen Image-Sampler-Hinweis.
Die unkomprimierten Exportdateien wurden vollständig dekodiert und statisch
validiert; das ersetzt keinen Godot-Sichtvergleich der Materialien und Augen.

`city_catalog.json` wurde vom bestehenden Materialisierer neu sortiert und
um genau fünf `unit_legacy_*`-Familien mit 20 GLBs ergänzt. Keine zuvor
enthaltene Familie wurde semantisch verändert oder entfernt. Diese Änderung
ist ein lokales Materialisierungsnebenprodukt, nicht automatisch ein neues
Produktfeature. Die semantische Deltaquittung steht in
`asset-city-catalog-materialization-delta.json`.

Keine `.uid`-Dateien oder Importcaches wurden durch diesen Agenten manuell
bearbeitet oder für einen Commit vorgemerkt. Private Rohquellen und Schlüssel
werden nicht in die öffentliche Dokumentation kopiert.

## Ergänzung: Workplace-Originale und Offline-Bakes

Elf tatsächlich fehlende Runtime-Originale wurden über das vorhandene gepinnte Produktionsrezept materialisiert: R4 aus den 29 vorhandenen Teilblobs, Taberna aus dem dokumentierten öffentlichen Payload. Die komplette Inputprüfung, der native Godot-Import, der Offline-Bake der zwei Sites, verify-workplace-bake, der nachfolgende Import und das Route-Grid bestanden. Belege: `workplace-input-receipt.json`, `workplace-bake-receipt.json`, `workplace-materialization-sequence.json`. Der erste Import wurde bei gleichzeitig laufenden Enginearbeiten mit SIGKILL beendet; der ruhige Fortsetzungslauf und alle nachfolgenden Schritte bestanden. Eine endgültige Ursache dieses SIGKILL wurde nicht gemessen. Keine manuelle Cacheänderung. Die generierten Gebäude-/Routendateien sind Materialisierung bestehender Quellen und keine neue Gebäudeimplementierung.
