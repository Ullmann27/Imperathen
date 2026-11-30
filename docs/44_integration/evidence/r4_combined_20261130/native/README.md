# Fabrica R4: tatsächlicher lokaler Native-Nachweis

Der abschließende, frisch angelegte Prüfstand besteht alle drei Compilerprüfungen,
den Import der elf originalen GLBs, den unveränderten Arbeitsplatz-Baker, die
31 Prüfungen des bestehenden R4-Laufzeittests und die 571 Prüfungen des neuen
platzierten Blasebalgs. Jeder native Prozess endet mit Exit 0; die unveränderte
native Fehlererkennung findet in den finalen Logs keine Fehler. Auch Warnungen
sind in diesen finalen Logs nicht vorhanden.

## Prüfgrenze und Herkunft

`final/fixture-inputs.json` bindet exakt 18 Eingänge: elf Original-GLBs, sechs
Produktionsskripte und das R4-Manifest. Alle 18 Dateien wurden vor dem Lauf
unverändert kopiert und danach erneut gegen ihre vollständigen Bytes geprüft.
Zusätzlich wurden alle 18 Eingänge beim Sichern dieser Belege nochmals mit dem
gemeinsamen lokalen Quellverzeichnis verglichen. Es handelt sich um einen
gezielten lokalen Prüfstand, nicht um einen vollständig materialisierten
Quellcheckout oder eine unabhängige GitHub-/GitLab-Gesamtabnahme.

Die Engine wurde mit dem unveränderten originalen Bootstrap ausdrücklich als
einzige Komponente installiert. Archivgröße, SHA256 und SHA512 wurden gegen den
bestehenden Lock geprüft. Die installierte offizielle Godot-4.7.2-Engine wurde
nach dem Lauf erneut über die Komponentenquittung und ihre vollständigen Bytes
bestätigt. `complete: false` in der Installationsquittung ist richtig: Android-SDK,
JDK und Exportvorlagen gehören nicht zu dieser Installation.

Die Originalmaterialisierung nutzt den bestehenden Stager einschließlich des
unveränderten Taberna-Pins. Die R4-GLBs werden aus den geprüften Originalteilen
zusammengesetzt. Weder Ersatzgeometrie noch ein bereits bearbeiteter Importcache
wurden in den abschließenden frischen Prüfstand kopiert.

## Tatsächlicher erster Fehler und Reparatur

Der erste Live-Test bestand intern 568 Prüfungen, meldete aber anschließend
59 verbliebene Objekte und native Freigabefehler. Deshalb lehnt `initial/job.json`
den Lauf korrekt ab, obwohl der Prozess Exit 0 und der interne JSON-Bericht
`passed: true` meldeten. Dieser erste Befund bleibt vollständig erhalten.

Die zusätzliche Orphan-Diagnose grenzt den Fehler auf das Root-Collider-
Negativfixture ein. Dessen rekursives Umschreiben sämtlicher Besitzer der
importierten GLB-Szene erzeugte widersprüchliche Szenenbesitzer; nach dem Laden
und Abbauen blieb ein zusätzlicher originaler Blasebalg-Unterbaum einschließlich
AnimationPlayer zurück. Der reparierte Prüffall erhält die interne
Besitzerstruktur und ordnet ausschließlich die importierte Instanz ihrem
temporären Testwrapper zu. Der eigentliche produktive Szeneabbau war in den
vorangegangenen normalen R4-Laufzeitprüfungen sauber.

Unabhängig davon zeigte die Quellprüfung einen weiteren konkreten Fehlerpfad:
Ein direkt nach `instantiate()` vorgenommener Cast auf Node3D verlor bei einem
nicht räumlichen Root die Referenz für dessen Freigabe. Die Runtime hält jetzt
zuerst den rohen Node und gibt einen unzulässigen Root samt Unterbaum frei.
Ein zusätzlicher echter Root-Negativfall und eine Orphan-Prüfung sichern diesen
Fehlerpfad. Keine ursprüngliche Prüfung wurde entfernt oder abgeschwächt.

## Gemessener Endzustand

- Vier vorhandene Qualitätsprofile, jeweils 49 tatsächliche Abtastungen des
  originalen Clips; beide Morphkanäle verändern sich um rund 0,995.
- Anheftungsfehler der beiden originalen Griffmarker: 0 m.
- Positionsdrift der platzierten animierten Originalwurzel: 0 m.
- Alle 67.267 ursprünglichen Fabrica-Kollisionsdreiecke erhalten;
  maximale Abweichung zur unveränderten Originalreferenz rund 0,000001907 m.
- Aktivierung, Ausblendung, Pause, wiederholter Aufbau, vollständiger Abbau und
  alle negativen Ressourcen-/Root-Fälle bestanden.

Der Mechanismus und seine Griffmarker sind geprüft. Eine neue NPC-Handbedienung
ist damit nicht behauptet. Renderergebnis, vollständige Spielwelt, Android,
physisches Gerät und Gesamtfreigabe bleiben ausdrücklich ungeprüft; die
entsprechenden Berichtsflags sind weiterhin false.

## Belege und unveränderte Schnittstelle

`summary.json` enthält die Quell- und Engine-Prüfsummen sowie das Inventar der
vollständig erhaltenen Artefakte. Ursprüngliche JSON-Berichte sind unverändert
kopiert. Textlogs und Diagnoseskripte liegen in JSON-Hüllen; `text`, ursprüngliche
Byteanzahl und SHA256 erlauben deren exakte Wiederherstellung. Es wurde kein
ursprünglicher Fehlerbeleg gelöscht.

Die Korrektur des Abbaufalls verändert keine öffentliche Runtime-Deklaration
gegenüber dem geretteten Live-Entwurf. `set_active(enabled: bool) -> void` bleibt
die bereits bekannte Ergänzung; es entstehen keine weiteren öffentlichen
Methoden, Signale oder Klassen. Der gemeinsame Integrator verantwortet weiterhin
die deterministische Indexregeneration und die vollständigen übergeordneten Gates.
