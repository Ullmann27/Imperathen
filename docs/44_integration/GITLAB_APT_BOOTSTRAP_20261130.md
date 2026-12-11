# GitLab-APT-Bootstrap: belegte Route und begrenzte Fehlerbehandlung

Basis ist GitHub `7b7650fc18209d042328d7e515b8f628b0821376`,
Tree `8b71a401af6cd34d7e479d1887315907927d1d8e`. Diese Korrektur betrifft
die CI-Infrastruktur. Eine erfolgreiche vollständige Paketinstallation, ein
Spielbau oder eine Geräteabnahme werden damit nicht behauptet.

## Anlass und tatsächlich ausgeführte Netzprobe

Der vorherige QA-Versuch blieb vor der Produktausführung bei APT hängen.
Ein gewöhnliches Update kann fehlende Indizes als Warnung behandeln; die
anschließenden Paketinstallationen haben dann keinen belastbaren Indexstand.

Die isolierte [Netzprobe 18489351087](https://gitlab.com/Ullmann27/Imperathen/-/jobs/18489351087)
verwendete den gepinnten Container
`ubuntu:24.04@sha256:562111b88caa79c71391c0c4d3c2114a7d5c35915c20561fd893cb1e07929e6b`.
Sie führte weder einen Produktcheckout noch eine Paketinstallation aus.
Die bisherige Route über archive/security.ubuntu.com überschritt beim strengen
Indexupdate 180 Sekunden und endete mit Exit 124. Das belegt den fehlgeschlagenen
Versuch, keine dauerhafte Unerreichbarkeit dieser Server.

Über `http://azure.archive.ubuntu.com/ubuntu/` bestanden dagegen die vier
signierten Indizes für `noble`, `noble-updates`, `noble-backports` und
`noble-security`. Drei tatsächlich heruntergeladene Pakete stimmten mit den
authentifizierten Indexdaten in Version, Architektur, Größe und SHA-256 überein:

| Paket | Version | Bytes |
|---|---|---:|
| libraw1394-11 | 2.1.2-2build3 | 26192 |
| libavc1394-0 | 0.5.4-5build3 | 15442 |
| libunibreak5 | 5.1-2build1 | 25012 |

Der ursprüngliche Ubuntu-Keyring blieb unverändert. Wegen des fehlgeschlagenen
Kontrollwegs endete der gesamte Diagnosejob weiterhin mit Fehler. Die positive
Aussage ist auf den tatsächlich bestandenen Azure-Weg und diese geprüften
Eingänge begrenzt. Sie garantiert keine dauernde Verfügbarkeit aller Pakete.

Originalbelege: [Route und Paketdaten](evidence/apt_bootstrap_20261130/route-diagnosis.json)
und [unveränderter relevanter Traceauszug](evidence/apt_bootstrap_20261130/runner-route-proof.json).
Die vollständigen InRelease-Dateien liegen im Diagnosejob-Artefakt; der lokale
Beleg enthält ihre im Runner ausgegebenen Hashes. Der Diagnose-Root und seine
Probe-YAML werden nicht in die Produktionskonfiguration übernommen.

## Korrektur

Der Bootstrap legt vor dem ersten Netzwerkzugriff Diagnoseartefakte an. Ein
globaler APT-Drop-in setzt HTTP-/HTTPS-Verbindungs- und Datentimeouts auf
20 Sekunden, höchstens einen zusätzlichen Versuch pro fehlgeschlagener Datei
und den strengen Update-Fehlermodus. Das Update selbst hat zusätzlich eine
Gesamtgrenze von 180 Sekunden plus fünf Sekunden zum Beenden. Die späteren
Installationen erben die Transportgrenzen; für sie wird keine feste
Gesamtlaufzeit behauptet.

In den vorhandenen zwei Ubuntu-Stanzas wird ausschließlich die bekannte URI
auf die feste Azure-Route umgestellt. Unbekannte Hosts, abweichende Suites oder
Signierpfade werden vor dem Download abgewiesen. Noble, Updates, Backports,
Security, Komponenten und sämtliche anderen Quellfelder bleiben erhalten.
Der vorhandene Schlüsselbund wird vor und nach dem URI-Wechsel gehasht.
Signatur-, TLS- und Pakethashprüfungen bleiben unverändert. Es gibt keinen
automatischen Ersatzweg bei einem fehlgeschlagenen Update.

`pipefail` erhält den tatsächlichen Fehlercode auch beim Mitschreiben über
`tee`. Das gilt ebenfalls für die getrennten direkten Paketinstallationen in
der Canonical-Konfiguration. Beide Releasejobs archivieren jetzt zusätzlich
`artifacts/gitlab/`, sodass frühe Bootstrapfehler dort nachvollziehbar bleiben.
Paketlisten, minimal/full-Verzweigung, JDK-Prüfung, SDK-Anschluss und bestehende
Produktbefehle bleiben erhalten.

## Gezielte Prüfung und Grenzen

[Der finale Nachweis](evidence/apt_bootstrap_20261130/verification.json) bindet
die vier Code-/Testdateien und die tatsächlichen Ausgaben:

- Bash-Syntaxprüfung bestanden.
- Zehn gezielte Bootstrapfälle bestanden, keiner übersprungen. Geprüft wurden
  Fehlerweitergabe, frühe Belege, persistente APT-Konfiguration, erhaltene
  JDK-/SDK-Verzweigung, URI-/Keyring-Erhaltung, Wiederholbarkeit und Ablehnung
  unbekannter URI-/Suite-/Signerwerte. Ein echter lokaler APT-3.0.3-Prozess
  verweigerte einen isolierten HTTP-503-Index; keine Pakete wurden installiert.
- Zwei bereits vorhandene YAML-Vertragsprüfungen bestanden. Ihre tatsächlichen
  Methoden wurden in der kleinen lokalen Fixture aus dem Test-AST ausgeführt;
  fremde Produktmodule wurden dabei nicht importiert. Der Runner ist vollständig
  im Nachweis enthalten. Das ist keine Ausführung der gesamten Canonical-Suite.
- Die bestehende Artefaktlisten-Erwartung verlangt jetzt ausdrücklich beide
  Pfade. Die ursprüngliche Root-YAML und der Architekturindex blieben bytegleich.

[Der unabhängige statische Review](evidence/apt_bootstrap_20261130/independent-review.json)
ist von den ausgeführten Tests getrennt. Die ergänzenden simulierten Perspektiven
lauten: Architektur — reine CI-Infrastruktur, keine Runtime-Schnittstelle;
QA — echte Fehlercodes, Quellenbegrenzung und Nachweiserhalt; Integration —
exakte Basis, kleine Dateiliste und unveränderte Produktjobs. Diese Perspektiven
ersetzen keine weitere Engine- oder Plattformausführung.

Die nächste vollständige QA-/Visual-Ausführung muss den integrierten neuen
Quellstand selbst prüfen. Dieser Fix erteilt keine Spiel-, APK-, Signatur-,
Dual-Plattform- oder Gerätefreigabe.

## Dokumentierte Werkzeuge

- [APT-Konfiguration und Dateiretries](https://manpages.ubuntu.com/manpages/noble/man5/apt.conf.5.html)
- [APT-HTTP-Transport und Timeout](https://manpages.ubuntu.com/manpages/noble/man1/apt-transport-http.1.html)
- [apt-get und strenges Update](https://manpages.ubuntu.com/manpages/noble/man8/apt-get.8.html)
- [Microsoft-Dokumentation der Ubuntu-Azure-Route, einschließlich Ubuntu24.04](https://learn.microsoft.com/en-us/azure/virtual-machines/linux/create-upload-ubuntu)
