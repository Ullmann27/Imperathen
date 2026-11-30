# APK-Manifestprüfung: vollständiger XML-Decoder und erhaltene Fehlerberichte

Stand: 30.11.2026. Basis dieses isolierten Fixes ist
`bb86f919f034fb6677640c509e6153ed22661456`. Keine Android-, Geräte- oder
Releasefreigabe wird daraus abgeleitet.

## Beobachteter Fehler und erhaltene Prüfgrenze

Der kanonische GitLab-Kandidat [18484134768](https://gitlab.com/Ullmann27/Imperathen/-/jobs/18484134768)
auf GitHub-Quelle `033c143c7049b450bca1e0bc9fd2b57e933f9353` exportierte tatsächlich
eine APK, endete aber fehlgeschlagen. Die ausgegebene Manifestprüfung hatte
`decoded_with: aapt`, `launchable_activity: null` und `apkanalyzer: null`.
Der unveränderte Validator muss diese fehlende XML-Evidenz als unvollständig
ablehnen. Das belegt keinen tatsächlich fehlenden Launcher in der APK.

Die große JSON-Ausgabe erreichte während der Payloadinventur das GitLab-Trace-Limit
von 4.194.304 Bytes. Der Builder bewahrte den JSON-Prüfbericht zuvor erst nach
erfolgreicher Validierung außerhalb des temporären Bauverzeichnisses auf.

## Korrektur im vorhandenen Werkzeugpfad

Der feste SDK-Pin umfasst zusätzlich `cmdline-tools;23.0`. Das originale Paket
enthält `apkanalyzer`; dessen `manifest print` liefert echtes XML für die bereits
vorhandene `parse_xml_manifest()`-Auswertung. Die Alternative `aapt2 dump xmltree`
liefert einen Baumdump und würde einen weiteren Parser erfordern.

Die offizielle Repository-Metadatei nennt das Linuxarchiv mit Buildkennung
`16111833`: 181.052.239 Bytes und SHA1
`e025545c62a8e64c7559119566a569fb1dec5f60`. Der vollständige tatsächliche Download
bestätigte beide Werte und SHA256
`0877a1d048fe4a24efe2eff536ca4223f7adeb58648bb81909d33c446918cfa8`.
Dateiname, Revision, Größe und beide Prüfsummen sind fest gebunden; es findet kein
schwebender SDK-Manager-Download statt. Der bestehende Temurin-Pin
`17.0.21.1+2` bleibt unverändert.

Der erste originale Decoderaufruf erzeugt drei SDK-`package.xml`-Dateien und
`.knownPackages`. Ein echter nachträglicher Bytevergleich hat diese Nebenwirkung
aufgedeckt. Der Bootstrap ruft deshalb den originalen Decoder einmal mit `--help`
auf, **bevor** er die vollständige SDK-Dateiinventur bindet. Er verwendet dafür
ausschließlich den bereits bytegeprüften gepinnten JDK. `--components sdk` ohne
diesen JDK sowie die falsche Reihenfolge `sdk jdk` brechen vor dem SDK-Download ab.
`--components engine` benötigt weiterhin weder SDK noch JDK.

Es werden keine Metadaten vom Bytevergleich ausgeschlossen und keine bestehenden
Prüfbelege nachträglich passend gemacht. Spätere zusätzliche oder geänderte Dateien
bleiben ein Fehler.

Der Builder speichert jeden Validierungsversuch unter eigenen
`.validation-<Kennung>.log`-/`.json`-Dateien neben dem vorgesehenen APK-Ziel.
Der vollständige redigierte Prozessoutput und vorhandene Originalbericht bleiben
auch bei Exitfehlern, Zeitüberschreitung oder ungültigem JSON erhalten. Die Konsole
zeigt einen begrenzten Fehlerauszug und eine kurze Liste erforderlicher Nicht-Pass-
Prüfungen. Eine frühere gültige APK und ihre Erfolgsberichte werden nicht ersetzt.
Alle bestehenden Quell-, Inhalts-, Signatur-, Paket- und Versionsgates gelten weiter.

## Tatsächlich ausgeführte Prüfungen

- **74 fokussierte Tests bestanden** nach SDK-Pin- und Builderänderung: bestehende
  Signatur-, Dialog-, Versions-, Paket-, Motion- und Snapshotregressionen sowie
  neue SDK- und echte Subprozessprüfungen. Die zusätzliche SDK-Metadatenursache
  wurde erst beim anschließenden vollständigen Bytevergleich festgestellt.
- Nach dieser eng begrenzten Bootstrapkorrektur: **frischer SDK-Aufbau erfolgreich**,
  anschließend **20 betroffene Tests bestanden**, ohne übersprungene Nativefälle.
- Neun Fälle verwenden echte mit AAPT2 kompilierte Binärmanifeste und das originale
  `apkanalyzer` unter dem gepinnten Java 17. Der gültige exportierte Alias mit
  privatem Ziel besteht; beide AAPT-Badging-Ausgaben lassen seinen Launcher aus.
  Sieben ungültige Launcher bleiben fehlgeschlagen. Ohne XML-Decoder bleibt derselbe
  gültige Alias ausdrücklich unvollständig nachgewiesen.
- Abschließend wurden **454 JDK-Dateien und 11.485 SDK-Dateien** mit den originalen
  `reusable()`-Prüfungen vollständig erneut gelesen: identische gebundene Bytes
  vor und nach allen nativen Manifestfällen, einschließlich der vier Metadateien.
- Fehler-, Timeout-, fehlende und beschädigte Berichte sowie ein fehlerhafter Bericht
  trotz Prozess-Exit 0 blockieren weiterhin jede APK-Promotion. Wiederholte Versuche
  erhalten getrennte Diagnosebelege; frühere erfolgreiche Dateien bleiben identisch.

Die reale Toolchain-Prüfung installierte nur JDK und SDK und meldet deshalb korrekt
`complete: false`. Die kleinen Manifestfixtures sind keine IMPERATHEN-Spiel-APKs.
Die gemeinsame neue Quellrevision benötigt weiterhin ihren vollständigen Build,
ihre APK-Prüfung sowie die getrennte Geräteabnahme.

Die vollständigen kleinen Nativeberichte, Original-Testausgaben, Quellenhashes,
Werkzeug-Receipt-Hashes und der vor/nach Bytevergleich liegen in
`evidence/android_manifest_decoder_20261130/`. Große offizielle Werkzeugarchive und
private Schlüssel werden nicht versioniert.

## Prüfperspektiven für die Integration

Die folgenden statischen Perspektiven sind simuliert; die oben genannten realen
Werkzeug- und Testausführungen sind separat belegt. Architect: vorhandener SDK- und
XML-Pfad, keine zweite Manifestarchitektur und keine Runtimeänderung. Bug-Hunter/QA:
fehlender Decoder, falsche Pins, ungültige Aliase, Metadatennebenwirkung und verlorene
Fehlerberichte sind gezielt abgedeckt. Lead Integrator: isolierte bb86-Basis,
unveränderte Freigabegrenzen und erforderliche frische Prüfung des gemeinsamen
Folgestandes. Der Runtime-Architekturindex wird durch diesen Infrastrukturfix nicht
inhaltlich verändert; der gemeinsame PR regeneriert seinen eigenen vollständigen Index.

## Primärquellen

- [Offizielle APK-Analyzer-Dokumentation](https://developer.android.com/tools/apkanalyzer)
- [Offizielle AAPT2-Dokumentation](https://developer.android.com/tools/aapt2)
- [Offizieller Android-Paketindex](https://dl.google.com/android/repository/repository2-1.xml)
- [Tatsächlich geprüftes Linuxarchiv](https://dl.google.com/android/repository/commandlinetools-linux-16111833_latest.zip)
