# Aquileia, Ostia und Capua

Vier einzeln bestellte Meshy-Figuren tragen jeweils ihr eigenes Mesh, Haut, Skelett und die drei Originalclips Idle 4, Walking und Running. Die Meshy-Originale, Animationen, JPG-Texturen und gebauten Runtime-GLBs liegen im privaten Produktionspaket. Die Prüfbilder sind ebenfalls privat.

| Rolle | Runtime-Familie | Höhe | Gehen je Zyklus | Laufen je Zyklus |
|---|---|---:|---:|---:|
| Terentia Prima, Lagerverwalterin in Aquileia | story_terentia_r2 | 1,63 m | 1,385 m | 2,812 m |
| Philon, älterer Hafenarbeiter in Ostia | story_philon | 1,74 m | 1,414 m | 2,922 m |
| Rutilus, Schule in Capua | story_rutilus | 1,81 m | 1,503 m | 3,109 m |
| Malchio, Schule in Capua | story_malchio | 1,77 m | 1,457 m | 3,011 m |

## Wiederherstellung

Für jede Person die fünf privaten Dateien original, rig, idle, walking und running bereitlegen. Das Werkzeug prüft die Identität anhand der festgehaltenen SHA-256. Bei Terentia zusätzlich die 4K-Neubemalung mit SHA-256 `681c9f63ac8150e6141cff9cfbe364a23352d0754b3c6033e477b8b5559fcee6` übergeben. Die erste bemalte Figur hatte einen weißen Bart und wurde als Rollenbesetzung verworfen. 48.180 Positionen und UV-Koordinaten sowie 150.000 Indizes stimmen zwischen ihrem Original und der korrigierten Bemalung exakt überein. Der Dateipräfix der unbrauchbaren Fassung ist in der Runtime unbesetzt.

Beispiel für Terentia mit den privaten Quelldateien im aktuellen Verzeichnis:

```sh
blender -b --python-exit-code 1 -P tools/characters/build_story_parent.py -- \
  --person terentia --original aquileia-original.glb --rigged aquileia-rig.glb \
  --texture aquileia-repaint.glb --clip idle=aquileia-idle.glb \
  --clip march=aquileia-walking.glb --clip run=aquileia-running.glb \
  --report terentia-build.json
godot --headless --path prototype --import
```

Die übrigen Rollen nutzen dieselben Argumente ohne `--texture`. Ihr Eingangspräfix ist ostia, rutilus oder malchio. Alle vier LODs und die beim Godot-Import extrahierten JPGs einschließlich ihrer Importbeschreibungen unter `res://assets/meshy/characters/` zusammen wiederherstellen. Größte Atlasbreite je LOD ist 2048, 1024, 512 und 256. Die Farb-, Normal- und Rauheit-/Metallkanäle behalten ihre eigene Zuordnung.

## Native Nachweise

```sh
godot --headless --fixed-fps 60 --path prototype --script res://tests/port_cast_district_test.gd
godot --headless --fixed-fps 60 --path prototype --script res://tests/meshy_motion_library_test.gd
godot --headless --fixed-fps 60 --path prototype --script res://tests/meshy_sole_contact_test.gd -- \
  --figures=story_terentia_r2,story_philon,story_rutilus,story_malchio
```

Mit verfügbarem Renderer erstellt `res://tests/story_face_review.gd -- AUSGABE --port-cast` zwölf Nahaufnahmen. `res://tests/port_cast_district_test.gd -- --pictures=AUSGABE` ergänzt beide Hafenansichten aus gleichem Blickwinkel. Die Kontaktprüfung misst an den tatsächlich skinierten Schuhflächen das 15. Höhenperzentil; zeitlicher Drift bei laufenden Ortswechseln und Gerätebildrate brauchen einen eigenen Nachweis.

Das vorhandene Kalibrierpaar ist Meshy Idle 4 (Action 244, 13,967 s). Die Gesprächsschicht überträgt damit die fünf überprüften Oberkörpergesten. Beide Füße, Handform, Kopf und Wurzel behalten ihre getrennte Führungslogik. Der Originalrig hat 28 Gelenke und keine einzeln artikulierten Finger oder Gesichtsblendshapes. Die vier zusätzlichen Unterarmgelenke des CharacterCore verteilen die Handgelenkdrehung. Die Herkunft der 4K-Textur und die drei Godot-Ansichten belegen weder Lippenbewegung noch einen fertigen Griff. Die Spielszene und ihre Spielstände werden über die unabhängigen Reise-/Schulprüfungen abgenommen.

## Rutilus erinnert sich an den gemeinsamen Herd

Die zwei Nahstufen tragen zusätzlich die Form `Smile`. Sie hebt die geschlossenen Mundwinkel im Originalmesh um bis zu 6,48 mm. Die Erinnerung im ersten Hofgespräch beginnt nach 0,20 s, erreicht bei 0,64 s ihren Ausdruck und kehrt bis 1,48 s zum gewöhnlichen Sprechen zurück. Beim Abbruch löst sich die Mundstellung sofort. Die Entscheidung, spätere ernste Nachrichten und die Rolle als Zuhörer haben diesen Ausdruck nicht.

LOD0 enthält 136 bewegte Originalvertices, LOD1 enthält 70. Ausgangspositionen, Normalen, UVs, Indizes, Blendgewichte und Texturen stimmen mit der vorherigen Nahstufe überein. LOD2 und LOD3 behalten das unveränderte Gesicht. Der normale Blender-Aufruf für Rutilus baut den Mundwinkel aus seinen metrischen Landmarken.

Zwei in Front und 35° geprüfte Lidschlussversuche wurden verworfen. Rutilus' Augenfarbe und Iris liegen auf der zusammenhängenden Gesichtsoberfläche. Ein Verschieben der vorhandenen Punkte ließ sichtbares Augenweiß stehen. Eine weiter gezogene Lidgrenze faltete angrenzende Wange und Augenbraue. Beide Versuche liegen ausschließlich im privaten Diagnosepaket. Prüfe den produktiven Ausdruck mit `godot --headless --fixed-fps 60 --path prototype --script res://tests/rutilus_smile_test.gd`. Mit Renderer und `-- --pictures=AUSGABE` entstehen vier direkt vergleichbare Bilder vom echten Rutilus in Capua.
