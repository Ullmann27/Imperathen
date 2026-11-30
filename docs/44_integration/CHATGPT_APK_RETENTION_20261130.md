# APK-Bau in ChatGPT und rollierende Aufbewahrung

Stand: 30. November 2026. Dieser Bericht dokumentiert geprüfte Werkzeugänderungen.
Er ist keine Abnahme einer neuen Spiel-APK.

## Auftrag und Ergebnis

Heinz möchte APKs in der verfügbaren ChatGPT-Ausführungsumgebung bauen lassen und
dauerhaft fünf erfolgreiche Fassungen aufbewahren. Die sechste erfolgreiche Fassung
verdrängt die erste, die siebte verdrängt die zweite. Daraus folgt ein Abschluss
nach jeder tatsächlichen Veröffentlichung, kein zeitgesteuerter endloser Neubau.

Implementiert sind das Retention-Modul, die feste Fünfer-Konfiguration, der
Anschluss an den vorhandenen Publisher, die Ausgabe der frisch geprüften
Dual-Plattform-Abnahme und getrennte Offline-Prüfjobs für GitHub und GitLab.
GitHub bleibt führende Quelle und zentraler APK-Downloadbestand. GitLab bleibt
zusätzliche unabhängige Prüfplattform. Der Publisher arbeitet weiter in einem
temporären Verzeichnis, das nach seinem Aufruf abgeräumt wird; die Rücklese der
APK im Retention-Modul wird gestreamt und erzeugt keine zusätzliche dauerhafte
APK-Kopie.

Die Umsetzung liegt auf einem eigenen Featurezweig. Sie verändert weder main noch
die bestehende Spielautorität. Die automatische Rotation greift bei Ausführung
des angeschlossenen Publishers auf diesem Code. Ein gespeicherter Featurezweig
aktiviert sie nicht rückwirkend für sämtliche bisherigen Downloads oder fremde
Publikationswege.

## Konkreter Ablauf

1. Der bestehende strenge Freigabepfad prüft erneut die tatsächlichen Provider-
   und Artefaktnachweise. Fehlende oder abweichende Quellen, Signaturen und
   Nachweise blockieren vor einer Veröffentlichung.
2. Ein deterministischer Marker bindet Source-Commit und Tree, Paketidentität,
   ARM64-APK, Größe, SHA256, Versionsdaten, akzeptierten Zertifikatfingerprint
   und die einzelnen Berichtsdateien. Keine boolesche Ersatzfreigabe.
3. Der vorhandene Publisher lädt die Dateien hoch und liest den veröffentlichten
   Release-Zustand zurück.
4. Das Retention-Modul lädt die komplette APK tatsächlich zurück und berechnet
   Größe sowie SHA256 selbst. Ein passendes API-digest allein reicht nicht.
   Auch die gebundenen Abnahmeberichte werden gelesen und geprüft.
5. Erst danach entsteht die unveränderliche Bestätigung im Release.
6. Bei mehr als fünf bestätigten verwalteten Fassungen werden die ältesten
   APK-Assets entfernt. Die Ordnung folgt der serverseitigen Veröffentlichungszeit
   und, bei Gleichstand, der Release-ID.
7. Vor jedem DELETE müssen fünf streng neuere bestätigte Fassungen vorhanden
   sein. Ein dauerhafter Lösch-Intent erlaubt die Wiederaufnahme nach einem
   Abbruch; anschließend wird die tatsächliche Abwesenheit der APK geprüft.

Nach erfolgreichem Abschluss bleiben die Versionen 1–5, danach 2–6, danach 3–7.
Während Upload, Prüfung oder Wiederaufnahme kann vorübergehend ein größerer
Bestand bestehen. Ein Bereinigungsfehler wird als Fehler gemeldet; er darf nicht
als abgeschlossene Fünfer-Aufbewahrung ausgegeben werden. Ein fehlgeschlagener
Build oder beschädigter Download verdrängt keine erfolgreiche Fassung.

Gelöscht wird ausschließlich die konkret gebundene APK-Asset-ID. Releases, Tags,
Quellhistorie, Originalassets, kleine Abnahmebelege, Schlüssel und Spielstände
werden nicht gelöscht. Wiederholungen stellen bereits ausgemusterte APKs nicht
wieder her. Wird eine Fassung während einer konkurrierenden Veröffentlichung
ausgemustert, liefert der Publisher dafür keinen aktuellen APK-Download zurück.

## Vorhandener Altbestand: noch keine globale Fünfer-Begrenzung

Die vollständige Release-/Asset-Inventur vom 30.11.2026, 08:54 UTC ergab:

| Befund | Wert |
|---|---:|
| Veröffentlichte Releases | 12 |
| Release-Assets insgesamt | 72 |
| Vorhandene APK-Assets | 13 |
| APK-Bytes insgesamt | 1.975.988.867 |
| Verwaltete Releases mit neuen Retention-Markern | 0 |

Quelle: [GitHub Release-API](https://api.github.com/repos/Ullmann27/Imperathen/releases?per_page=100&page=1).
Die Release-Seite und anschließend sämtliche Asset-Seiten jedes Releases wurden
vollständig gelesen. Ein historischer Grafik-Release enthält zwei APK-Varianten.
Die API-Prüfsummen wurden inventarisiert, aber diese Alt-APKs nicht neu heruntergeladen
oder abgenommen. Es erfolgte keine echte Asset-Löschung.

Die neue Regel übernimmt solche historischen Dateien ausdrücklich nicht allein
anhand ihres Namens oder eines API-Hashes. Die Zuordnung und Bereinigung dieses
Bestands bleibt ein notwendiger Migrationsanschluss. Solange er fortbesteht, darf
weder ein globales Maximum von fünf APK-Dateien noch bereits eingesparter Speicher
behauptet werden. Bestehende zeitbasierte CI-Artefakte sind ebenfalls kein
zählbasierter Fünfer-Nachweis und werden durch diesen Release-Adapter nicht
automatisch zu verwalteten Nutzerdownloads.

## Quellenbasis und erhaltene Vorarbeit

Produktbasis:
[d680784f82e721242ed079dd3d9e6c80c18232c1](https://github.com/Ullmann27/Imperathen/commit/d680784f82e721242ed079dd3d9e6c80c18232c1),
GitHub PR #227, integration/github-gitlab-quality-20261130.

Der bereits in PR #225 angenommene Publikationsschutz stammt von
[75b2eed6e233e38282d21e6da80cfe8a16733b08](https://github.com/Ullmann27/Imperathen/commit/75b2eed6e233e38282d21e6da80cfe8a16733b08).
Dessen Verifier, Freigabeguard, Publisherergänzung und zugehörige Regressionen
werden hier erhalten. Der übrige parallele Produktfortschritt wird nicht durch
einen älteren reinen Governancezweig ersetzt.

Modul und Protokolltests wurden separat auf
[1a76486dac7fe44527ac969892b44272e64b2ca7](https://github.com/Ullmann27/Imperathen/commit/1a76486dac7fe44527ac969892b44272e64b2ca7)
gesichert. Der abschließende Anschluss baut darauf auf.

Der veröffentlichte GitLab-Produktbaum auf 4ab10ae5079ec89d04d36ba15ffedfbffb57b571
war in allen 5.871 versionierten Dateien einschließlich Modus mit der GitHub-
Produktbasis identisch. Verschiedene Commit-IDs bleiben trotzdem verschiedene
Provenienz. Eine API-Inhaltsspiegelung darf die noch nötige Übertragung der
kanonischen Git-Commitobjekte nicht als erledigt ausgeben.

## Tatsächlich ausgeführte Prüfungen

Die [maschinenlesbare Testquittung](CHATGPT_APK_RETENTION_TESTS_20261130.json)
enthält vollständige Befehle, Ausgaben, Exitcodes und SHA256 der geprüften Dateien.

| Prüfgruppe | Erfolgreiche Tests |
|---|---:|
| Retention-Protokoll | 29 |
| Publisher-/Retention-Anschluss | 13 |
| Bestehende Veröffentlichung und Motion-Grenzen | 11 |
| Frische Dual-Plattform-Abnahme und CLI-Ausgabe | 25 |
| Provider-Provenienz | 21 |
| **Python insgesamt** | **99** |
| Architektur-Generatorregressionen | **14** |

Der Architekturindex wurde für die vorhandenen 280 Runtime-Skripte regeneriert
und anschließend auf Aktualität geprüft. Git-Diff-Prüfung und Parsing der vier
betroffenen YAML-Konfigurationen waren erfolgreich. Es wurden keine Runtime-,
Node-, Save- oder Assetdateien geändert.

Die Tests verwenden ausdrücklich synthetische APK-Bytes und kontrollierte
Provider-/Serverfixtures. Sie umfassen die Folge 1–7, echte Byte-Streams trotz
passender API-Metadaten, vollständige Pagination, Crash-Wiederaufnahme, verlorene
Uploadbestätigungen, parallele Veröffentlichungen, fremde IDs/Signaturen sowie
bereits ausgemusterte Veröffentlichungen. Sie ersetzen weder einen Spielbau
noch eine echte Remote-Publikation.

### Drei getrennte simulierte Prüfschritte

- **Godot Architect:** Keine Node- oder Laufzeitarchitektur geändert; bestehende
  Spielautorität, Gates und Quellenstand erhalten. Öffentliche Schnittstellen sind
  prepare_marker, finalize_publication, inspect_inventory und der bestehende
  Publisher mit frischer Abnahmerückgabe.
- **Bug-Hunter/QA:** Unabhängige Quellprüfung fand eine neu auftauchende fremde
  Signaturkohorte zwischen Lösch-Intent und DELETE sowie eine blockierende FIFO-
  Dateieingabe. Beide Fehler wurden zuerst gegen den alten Code reproduziert
  und dann mit gezielten Regressionen korrigiert. Die CLI serialisiert außerdem
  vollständig vor dem create-only-Schreiben und weist NaN zurück.
- **Lead Integrator:** Den echten Publisher vor und nach Retention abgesichert,
  Altbestand getrennt inventarisiert, sämtliche 99 Tests und Architekturprüfungen
  ausgeführt, Sparse-Checkout-Abhängigkeiten und reine Werkzeug-Prüfjobs ergänzt.

GitHub Releases bietet keine atomare Transaktion über Bestandsprüfung, parallele
Publikation und Asset-DELETE. Der vollständige Zustand wird unmittelbar vor
der Löschung erneut geprüft. Eine garantierte globale Sperre gegenüber beliebigen
gleichzeitigen Administratoränderungen wird nicht behauptet; beteiligte Publisher
müssen denselben Vertrag und den verbindlichen Signierer beachten.

## Stand des tatsächlichen APK-Baus

In diesem Durchgang wurde keine neue Spiel-APK gebaut, signiert oder freigegeben.
Der lokale Bauversuch installierte zunächst Temurin JDK 17.0.21.1+2 und prüfte
dessen Originalarchiv. Die SDK-Installation scheiterte beim zusätzlichen offiziellen
Android-CLI-Download mit Connection refused. Android-Plattform und Build-Tools
wurden damit nicht als vollständig installiert bestätigt. Die Godot-Android-
Exportvorlagen wurden nicht vollständig heruntergeladen oder installiert.

Die Ausführungsumgebung fiel anschließend aus und wurde neu bereitgestellt.
Die vorübergehende Installation unter /home/agent war danach nicht mehr vorhanden.
Sie wird ausdrücklich nicht als jetzt verfügbare Werkzeugkette ausgegeben.

Ein paralleler lokaler Workflowadapter war zuvor unter tools/ci/cloud_workflow.py
beobachtet worden; er kennzeichnet lokale Läufe korrekt als local_chatgpt.
Der beobachtete Stand war noch unversioniert und wird hier weder erfunden,
überschrieben noch als kanonisch freigegebener Bauweg ausgegeben.

Für die konkrete Gesamtauslieferung fehlen weiterhin der vollständige aktuelle
Build-/Abnahmelauf, die kanonische gemeinsame Commit-Provenienz und die echten
gebundenen Provider-/Signaturnachweise. Die erforderliche freigegebene
ci/dual-platform-policy.json wird nicht durch erfundene Engine- oder Zertifikatpins
ersetzt. Der historische Publisher besitzt außerdem noch kein freigegebenes
aktuelles Nullstand-Profil.

Diese Hindernisse verhindern die neue Gesamtauslieferung; sie lockern keine
Prüfung und rechtfertigen keinen alten oder unvollständigen APK-Ersatz.

## Anschlussbefund aus dem ersten unabhängigen CI-Lauf

GitLab-Pipeline 3131557176, Job 18480886493 führte die 42 Retention-/Anschlusstests
und elf vorhandenen Publikationstests erfolgreich aus. Anschließend scheiterte
von 25 Guard-Tests der echte temporäre Git-Checkout, weil im schlanken Ubuntu-
Jobcontainer das Programm git fehlte (FileNotFoundError). Die CI-Vorbereitung
installiert deshalb zusätzlich git. Der Test und die Produktgrenzen bleiben
unverändert. Der weitere unabhängige Lauf wird im verknüpften Review dokumentiert.
Die erste lokale Testquittung bleibt ein unveränderter Nachweis des davor gelesenen
Konfigurationsstands; ihre Werkzeugquellen wurden durch diesen CI-Fix nicht geändert.

GitHub-Run 46387093222 endete ebenfalls als failure, ohne einen einzigen ausgeführten
Jobschritt. Das ist kein fehlgeschlagener Retention-Test; eine erfolgreiche
GitHub-Ausführung wird daraus nicht behauptet.
