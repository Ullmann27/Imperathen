# Brunnen-Filmkamera: Sichtlinie und Figurenzustand

Basis: `bd4b711560ca798d6163f2f30682d41ebef2606a`. Dieser abgegrenzte
Korrekturabschnitt betrifft die vorhandene `well`-Einstellung des
`OpeningDirector`; die normale Schulterkamera wird separat bearbeitet.

## Reproduzierter Fehler

Die Brunnen-Einstellung war von der vorhandenen Kulissen- und Figurenprüfung
ausgenommen. Sie konnte trotz verdeckter Augenlinie oder einer Kameralinse in
einem echten Physikhindernis unverändert abgespielt werden. Marcus erhielt
außerdem keinen Detail-Lock und wurde über den festen Szenenpfad auch dann als
Sprecher animiert, wenn sein Elternknoten ausgeblendet war.

Der neue unveränderte native Regressionsfall meldet auf der Basisquelle
**40 Kontrollen und sechs Fehlschläge**. Die beiden Kontrollhindernisse belegen,
dass der ursprüngliche Blick beziehungsweise die ursprüngliche Linse tatsächlich
blockiert sind. Der Test verwendet keine behauptete Originalfigur: seine
ausdrücklich benannten Fixture-Actors liefern den tatsächlichen öffentlichen
Blick-/Detail-/Posenvertrag an den unveränderten Produktions-Director.

## Änderung

- Die Einstellung nutzt die tatsächlich sichtbare Figur aus der gemeinsamen
  Besetzungsabfrage. Ein fehlender oder versteckter Marcus wird nicht erzeugt,
  eingeblendet oder durch eine andere Figur ersetzt. Alte Reviewwelten ohne
  diese Schnittstelle behalten ihren bestehenden Szenenpfad.
- Die Kamera richtet ihre Komposition an der aktuellen Augenlinie aus. Die
  vorhandene Kamerafahrt und ihre Brennweiten bleiben erhalten.
- Der vorhandene begrenzte Suchlauf für alternative Kamerapositionen prüft jetzt
  auch die Brunnen-Einstellung: Kulisse, Linsenvolumen, Figurenabstand sowie eine
  zusätzliche freie Augenlinie. Die Figuren werden dafür nicht verschoben.
- Der bestehende Detail-Lock gilt während dieser Einstellung und wird beim
  Beenden freigegeben. Eine während der Sequenz verschwindende Figur wird nicht
  weiter als sichtbarer Sprecher behandelt.
- Der alte Director-Test benennt Marcus nun auch in seiner bereits vorhandenen
  Besetzungstabelle; seine ursprünglichen Prüfungen bleiben erhalten.

## Tatsächliche native Prüfung

Godot `4.7.2.stable.official.ed1daf0bf`, headless, separater kleiner Prüfstand mit
Original-Quellen, Original-PNGs und den von der vorhandenen Gesamtprüfung
dynamisch benötigten Original-GLBs. Die zusätzlichen Originalbytes wurden gegen
die Git-Blob-IDs der Basisrevision geprüft. Godot hat sie selbst neu importiert;
kein Importcache wurde übernommen oder verändert.

| Prüfung | Ergebnis |
|---|---|
| Neue Brunnen-Regression, Basisquelle | 40 Kontrollen, 6 Fehler, Exit 1 |
| Identische Regression, reparierte Quelle | 40 Kontrollen, 0 Fehler, Exit 0 |
| Vorhandene Director-Regression | 455 Kontrollen, 0 Fehler, Exit 0 |
| Abschließende Import-/Laufzeitlogs | Keine Warnungen oder Enginefehler |

Die neue Regression prüft Kopf-/Rumpfpunkte im Frustum bei 1280 × 720 und
1180 × 1312, zwei echte Hindernisfälle, die freie Augenlinie, Kameravolumen,
reduzierte Bewegung, versteckten Marcus, erhaltene Figurentransforms und die
Rückgabe an die unveränderte Spielkamera.

Der erste Versuch der bestehenden Gesamtprüfung hatte fehlende dynamische
Ressourcen und wurde trotz seines internen Zählers ausdrücklich nicht akzeptiert.
Nach Bereitstellung der exakten Originaldateien ist der oben genannte letzte
Lauf sauber. [Quellenhashes und Ergebnis](evidence/well_camera_20261130/receipt.json),
[Originale Eingangsinventur](evidence/well_camera_20261130/inputs.json),
[Basisfehler](evidence/well_camera_20261130/baseline.log),
[Reparaturprüfung](evidence/well_camera_20261130/fixed.log),
[bestehende Director-Prüfung](evidence/well_camera_20261130/opening-director.log).

Im vollständig materialisierten Projekt sind die Tests aufrufbar mit:

```sh
godot --headless --path prototype --script res://tests/opening_well_camera_test.gd
godot --headless --path prototype --script res://tests/opening_director_test.gd
```

## Grenzen

Das ist eine native Kamera-/Zustandsregression, keine gerenderte Kunstabnahme,
kein vollständiger Missionsdurchlauf und kein Android-/Fold7-Nachweis. Die
endliche Suche bestätigt die geprüften Hindernisfälle, nicht eine mögliche
Sichtposition in jeder vollständig eingeschlossenen Szene. Die übrigen
Bewegungs-, Asset-, Story- und APK-Aufträge bleiben getrennt offen.

Architekturperspektive: dieselbe Kamera- und Figurenautorität, keine neue
öffentliche Schnittstelle. QA-Perspektive: reproduzierter ursprünglicher Fehler,
echte Physik und unveränderte Ausgangskontrollen. Integrationsperspektive: nur
Director, zugehörige Tests und nachvollziehbare Belege; kein Main-Merge und keine
Behauptung einer APK-Gesamtfreigabe.
