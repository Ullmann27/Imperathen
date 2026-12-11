# Lokale Baufähigkeit – 01.12.2026

## Ergebnis und Beleggrenze

Die vorhandene Godot-Engine ist für native Headless-Prüfungen verwendbar. Eine
vollständige, zu den Projektpins passende Android-Toolchain ist nicht vorhanden.
Der einmalig ausdrücklich autorisierte normale Xvfb-Fähigkeitsprobelauf scheiterte
vor dem Godot-Start. Es entstanden weder ein Framebufferbild noch ein
Rendererbeleg. Deshalb ist die unveränderte vollständige APK-Pflichtstrecke mit
ihren tatsächlichen Aufnahmen auf diesem Host derzeit nicht abgeschlossen.

Diese Bestandsaufnahme ist keine Spiel-, APK-, visuelle oder Geräteabnahme.
Der Checkout war während der Aufnahme ein Integrationsarbeitsbaum; sein HEAD ist
keine Behauptung einer fertig geprüften gemeinsamen Quellrevision.

Maschinenlesbarer Befund mit Zeitpunkt, Pfaden und Herkunft:
[observations.json](evidence/build_capability_20261201/observations.json).
Die kleinen Originalausgaben und die vorbereiteten Probedateien liegen im
gleichen Verzeichnis. `SHA256SUMS.txt` bindet diese Dateien und diesen Bericht;
die Prüfung erfolgt vom Repositorywurzelverzeichnis aus mit
`sha256sum -c docs/44_integration/evidence/build_capability_20261201/SHA256SUMS.txt`.

## Tatsächlich vorhandene Werkzeuge

| Werkzeug | Nachgewiesener Zustand |
|---|---|
| Godot | `/usr/local/bin/godot`, tatsächlich `/opt/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64`; `4.7.2.stable.official.ed1daf0bf` |
| Enginebytes | 146.414.384 Bytes; SHA-256 `8d106cbe6144c2dc7e881d61d2429c1a8a76e6b22ef48bd5e48dcf934953f71e` |
| Blender | `/usr/bin/blender`, 4.3.2 |
| Blender-Fähigkeit | Tatsächlich ausgeführter Hintergrundprobelauf: NumPy 2.2.4, `numpy_dot=14`, `EXPORT_SCENE_OT_gltf`, Exit 0; keine Bildberechnung |
| FFmpeg | `/usr/bin/ffmpeg`, 7.1.5 |
| Java | System-JRE 21.0.13.1; vorhandener zusätzlicher JDK-Cache ebenfalls 21.0.13.1, mit `javac`; kein passender JDK-17-Nachweis |

Die frisch erneut gehashten Enginebytes stimmen mit dem bereits versionierten
Komponentenbeleg `evidence/r4_combined_20261130/native/engine-component.json`
überein. Das ist keine neue Archivübertragung. Der bestehende QA-Runner akzeptiert
`--godot /usr/local/bin/godot`; dafür ist kein Engine-Download erforderlich.

Der Android-Bootstrap verwendet dagegen nur vorhandene Komponenten mit passendem
Originalpin und vollständig erneut geprüfter Dateienquittung. Ein einfacher
Symlink auf einen fremden Installationsordner ersetzt diesen Vertrag nicht.

## Ein tatsächlicher Framebuffer-Versuch

Der vorhandene Cache
`/workspace/scratch/2c007901863c/runtime/renderer/xvfb.deb` wurde lokal vollständig
gehasht: 3.198.660 Bytes, SHA-256
`893d87bf159b6de077a929fc796a73c39f837d45310b2076e3eeebebb80552b6`.
Paket: `xvfb 2:21.1.16-1.3+deb13u4`, amd64. Die vorhandenen Dateien `Xvfb` und
`xvfb-run` wurden bytegenau mit ihren Originalmitgliedern dieses DEB verglichen;
`ldd` meldete keine fehlende Bibliothek.

Vor dem Start fehlten sowohl `/tmp/.X190-lock` als auch `/tmp/.X11-unix/X190`.
Der Originalwrapper wurde genau einmal auf `:190` mit seiner unveränderten
Xauthority-Verwendung und `-nolisten tcp` ausgeführt. Der wesentliche Aufruf war:

```sh
PATH="/workspace/scratch/2c007901863c/runtime/renderer/usr/bin:$PATH" \
LIBGL_ALWAYS_SOFTWARE=1 \
/workspace/scratch/2c007901863c/runtime/renderer/usr/bin/xvfb-run \
  --server-num=190 \
  --error-file=/home/agent/imperathen-framebuffer-probe-20261201/xvfb.log \
  --server-args="-screen 0 1280x720x24 -nolisten tcp" \
  python3 -B -u /home/agent/imperathen-framebuffer-probe-20261201/retain_display.py
```

Exit 1: `xvfb-run: error: Xvfb failed to start`. Der verlustfrei erhaltene
[Xvfb-Log](evidence/build_capability_20261201/xvfb.log) meldet:

```text
Unable to open socket for local
Unable to open socket for unix
Cannot establish any listening sockets
```

Ein konkreter `errno` steht nicht im Log. Insbesondere wird daraus kein belegtes
`EPERM` und keine konkrete Betriebssystemursache erfunden. Der vorbereitete
Godot-Prozess wurde nicht erreicht. Es gab keinen weiteren Versuch, keine andere
Transportart, keine Rechteänderung und keinen erhaltenen nutzbaren Grafikserver.
[capability-status.json](evidence/build_capability_20261201/capability-status.json)
ist eine unveränderte Kopie des unmittelbar danach erzeugten lokalen Befunds.

## Android-Pins und Speicher

| Eingang | Erforderlich | Lokal gefundener Cache |
|---|---|---|
| JDK | Temurin 17.0.21.1+2 | 21.0.13.1+2 |
| SDK-Plattform | API 35, Revision 2 | API 36 |
| Build-Tools | 35.0.1 | 35.0.0 |
| Platform-Tools | 37.0.3 | 37.0.1 |
| Command-line Tools | 23.0 | 19.0 |
| Android-Templates | Godot 4.7.2.stable | Keine passenden Dateien gefunden |

Die gezielte Dateisuche unter `/workspace/scratch`, `/opt` und `/home/agent` fand
keine passenden Template-/JDK-17-Dateien oder passenden benannten Originalarchive.
Das ist keine Aussage über den Inhalt beliebiger fremder Archive. Die tatsächlich
gelesenen SDK- und JDK-Metadaten wurden unverändert mitgesichert.

Die gesperrten Originalarchive der fehlenden Komponenten umfassen ohne Engine
1.791.836.785 Bytes. Der historische, vollständig geprüfte Installationsbeleg
`evidence/local_android_integration_20261130/verified-toolchain.json` nennt für
diese Komponenten 845.052.138 installierte Nutzbytes. Diese alten Größen belegen
keine heute vorhandene Installation. Es wurde nichts heruntergeladen.

Die Speichermessung um 03:58:43 UTC ergab:

| Bereich | Verfügbar |
|---|---:|
| `/tmp` | 1.463.889.920 Bytes |
| `/home/agent` | 5.225.676.800 Bytes |
| `/workspace` | 769.343.488 Bytes |
| RAM `MemAvailable` | 3.856.600 KiB |
| Swap | 0 |

`/tmp` und `/home/agent` sind tmpfs-Mounts und teilen den physischen RAM. `/opt`
ist schreibgeschützt; seine angezeigte freie Kapazität ist kein beschreibbares
Bauvolumen. `/mnt` existiert nicht. Der Library-Mount wurde nicht als Scratch-
oder Codeablage verwendet.

`build_android_prototype.py` kopiert das Projekt in einen isolierten temporären
Ordner, importiert dort frisch, erzeugt eine temporäre APK und kopiert diese vor
der atomaren Übernahme vollständig zum Ziel. Zusätzlich zum bestehenden Bestand
fallen somit mindestens Projektkopie, Importcache und vorübergehend zwei
APK-Dateien an. Aktuelle Quellen allein bestimmen diesen späteren Bedarf nicht;
die endgültigen Ressourcen- und Importgrößen sind gesondert zu messen.

## Externe Ausführung: aktuelle und historische Aussagen trennen

- **GitLab:** Der Hauptagent meldete am 01.12.2026 HTTP 403 mit
  `Your account has been blocked`. Dieser Befund wird hier ausdrücklich als
  Hauptagentenbeobachtung übernommen; die Rohantwort liegt diesem Paket nicht bei.
  Dieser Agent hat GitLab nicht erneut abgefragt und keinen anderen Zugang benutzt.
- **GitHub Actions:** Die früheren Jobs 142190089315, 142190090020 und
  142190088414 zum Commit `001d671571c9207292a294cb4b5baa6fbd10d705`
  hatten eine Billing-Sperre vor dem Start gemeldet. Das ist historische Evidenz;
  es wurde heute kein neuer Workflow gestartet und der Kontostatus nicht erneut
  geprüft.
- **Render:** Der Connector war erreichbar, aber eine bestätigte Zuordnung des
  Projektworkspaces fehlte. Kein Workspace wurde gewählt oder gewechselt und kein
  Dienst angelegt, verändert oder gestartet.

Keine APK wurde gebaut, kein Signierschlüssel erzeugt und keine vollständige
Freigabe erteilt. Die aktuellen Blockaden rechtfertigen weder abgesenkte Gates
noch erfundene Aufnahme-, Download- oder Gerätebelege.
