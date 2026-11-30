# Isolierte Autorenwerkzeuge: MPFB 2.0.18

Dieses Werkzeug stellt den offiziellen, gepinnten MPFB-Quellrelease als lokale
Blender-Erweiterung bereit. Es ersetzt keine Spielcharaktere, Rigs oder
CharacterCore-Autorität. Python 3.11+ und laut Hersteller Blender 4.2+ sind nötig.

```sh
python3 mpfb_toolchain.py install --root /mnt/data/imperathen_authoring_tools_20261129 --archive /absoluter/pfad/mpfb2_v2.0.18_source.zip
python3 mpfb_toolchain.py smoke --root /mnt/data/imperathen_authoring_tools_20261129
python3 mpfb_toolchain.py open --root /mnt/data/imperathen_authoring_tools_20261129
```

Ohne `--archive` lädt `install` das Originalarchiv herunter. Der Download ist
auf 50 MiB, die ausgewählte Erweiterung auf 100 MiB entpackte Daten begrenzt.
SHA256, Version und sichere Archivpfade werden geprüft. Originale bleiben
unverändert. Erneutes `install` kontrolliert die erfassten Dateihashes.

`smoke` registriert MPFB tatsächlich in Blender und erzeugt einen echten
Basis-Menschen aus den mitgelieferten Daten. Es speichert nur einen isolierten
Prüfbericht und eine kleine Blender-Datei im Werkzeugverzeichnis. Es rendert
nicht. Während großer Cycles-Jobs wird dieser Test nicht parallel gestartet.
`open` startet einen gesonderten Blender-Arbeitsbereich mit aktiviertem MPFB.

Die Prozessumgebung leitet sowohl `BLENDER_USER_RESOURCES` als auch die
Konfigurations-, Script-, Daten- und Extension-Unterpfade in `--root` um.
Vor Add-on-Registrierung werden `resource_path(USER)` und alle Einzelpfade
geprüft. Die normalen Blender-Voreinstellungen werden weder geladen noch
gespeichert. Offline-Modus verhindert MakeHuman-Netzwerkautodetektion.

## Original und Lizenz

- https://github.com/makehumancommunity/mpfb2/releases/tag/v2.0.18
- https://github.com/makehumancommunity/mpfb2/archive/refs/tags/v2.0.18.zip
- Archiv: 45.601.989 Bytes; SHA256 `ada7c4ff11e79cf6ed9b441bccabc52c9359f2848b988f66e89c14c30b21fed7`.
- Manifest: https://github.com/makehumancommunity/mpfb2/blob/v2.0.18/src/mpfb/blender_manifest.toml
- Releasehinweise: https://static.makehumancommunity.org/mpfb/releases/release_2018.html
- Code: GPL-3.0-or-later; mitgelieferte grafische Daten: CC0-1.0.

Alle drei unveränderten Lizenzdateien werden mitinstalliert. `install_receipt.json`
erfasst die tatsächlich bereitgestellten Dateien mit SHA256. Die deklarierte
Mindestversion ist Blender 4.2.0; 4.3.2 erfüllt diese Bedingung. Ein bestandener
Funktionstest wird ausschließlich durch einen aktuellen `smoke_report.json`
mit `status=passed` belegt. Ein abgebrochener Prozess überschreibt frühere
Erfolgsstände und kann deshalb keinen alten PASS als neuen Nachweis ausgeben.

Die Blender-Extensions-Webseite war beim Abruf am 29.11.2026 mit HTTP 403
gesperrt. Das separat veröffentlichte GitHub-Quellarchiv war regulär verfügbar.
Diese Installation ist aus dem Source-Release hergestellt, kein behaupteter
Download eines vorgefertigten Blender-Extensions-Pakets.

Community-Kleidung, Haut, Haare oder Animationen sind nicht zusätzlich
heruntergeladen. Deren Lizenzen sind einzeln zu prüfen. Das Prüfmesh ist kein
historisch gestalteter, animierter, in Godot integrierter oder auf Android
abgenommener NPC.

## Terrain3D

Terrain3D 1.1.0 wurde als MIT-lizenzierter Kandidat geprüft. Für diese Phase
bleiben IMPERATHENs bestehende Terrain-, Material- und Streaming-Zuständigkeiten
autoritativ. Ein zusätzlicher Terrain-Owner wäre eine eigene Migration und
wird nicht allein wegen der Werkzeugliste eingebaut. Die offizielle Dokumentation
bezeichnet Android weiterhin als experimentell. Eine Installation wäre noch
kein Beleg einer performanten offenen Welt.

Quellen: https://github.com/TokisanGames/Terrain3D/releases/tag/v1.1.0-stable
und https://terrain3d.readthedocs.io/en/stable/docs/platforms.html.

## Tatsächlicher Prüfnachweis, 29.11.2026

MPFB 2.0.18 wurde in Blender 4.3.2 nach vollständiger Pfadisolation erfolgreich
registriert. `HumanService.create_human` importierte den echten mitgelieferten
Basiskörper: 19.158 Vertices, 18.486 Polygone, eine UV-Ebene, Höhe 1,6594 m.
Alle Koordinaten waren endlich; eine echte Blender-Datei wurde gespeichert.
Ressourcenwurzel und MPFB-Benutzerdaten lagen im isolierten Werkzeugverzeichnis;
anschließend existierte kein globales MPFB-Konfigurationsverzeichnis.
Dieser Nachweis gilt für das Autorenwerkzeug und die Basiskörpererzeugung,
nicht für Spiel-Rigging, Ausrüstung, visuelle Qualität oder Android.

## Open Image Denoise 2.5.1

Der lokale Blender-4.3.2-Build enthält keinen internen OIDN-Denoiser.
`python3 tools/art/authoring_tools/install_oidn.py --root /tmp/imperathen_oidn_251`
installiert deshalb das offizielle, SHA256-gepinnte Linux-Paket isoliert.
Archiv 66.613.458 Bytes, entpackt 111.984.016 Bytes, Apache-2.0 mit den
ursprünglichen Drittanbieterhinweisen. SHA256:
`743c3e2aff8c220d5d70fe6cb970fb3d36f2702d2693c61d1d148e404cf37cd6`.

Quelle: https://github.com/RenderKit/oidn/releases/tag/v2.5.1.
Der CPU-RT-CLI-Test mit 128×96 Float-Pixeln, beiden Hilfspassfiltern und
abschließender HDR-Entrauschung bestand. Die separate Pferdeproduktion
enthält die vollständig geprüfte EXR→PFM→OIDN→AgX→16-Bit-PNG-Pipeline.
Keine 3D-Geometrie, Shader, originalen Passdateien oder Runtime-Systeme
werden durch OIDN ersetzt. Die Entrauschung bleibt ein nachfolgender
Autorenprozess; den endgültigen 4K-Pferderender muss dessen eigener
Prüfbericht und die Sichtprüfung bestätigen.
