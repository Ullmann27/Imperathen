# APK-Projektprofil: IMPERATHEN

Stand: 30.11.2026. Zusammen mit dem [gemeinsamen Produktions- und Auslieferungsstandard](docs/APK_PRODUCTION_AND_DELIVERY.md) sowie `AGENTS.md` und dem Architekturindex des aktiven Produktzweigs lesen.

## Quelle und richtiger Einstieg

Dieser PR richtet sich an den unten genannten aktiven Produktzweig. Er bleibt
unzusammengeführt; die aktive Quellrevision und vorhandene Kandidatenpins werden
nicht verschoben. Die separate Dokumentationsübernahme in `main` ersetzt diesen
aktuellen Produktstand nicht.

- GitHub: https://github.com/Ullmann27/Imperathen
- GitLab: https://gitlab.com/Ullmann27/Imperathen (Projekt 89577832).
- Geprüfter aktiver Produktzweig: `integration/github-gitlab-quality-local-apk-20261130`, Commit `bd4b711560ca798d6163f2f30682d41ebef2606a`.
- `main` stand vor der separaten Dokumentationsübernahme in main auf `e9e1bb16da02de9217e422fa013fdafdb5b80a80` und enthielt nur einen historischen README-Einstieg. Daraus keinen aktuellen Spielbau starten. Dieser Dokumentations-PR führt weder den aktiven Produktzweig noch fremde Projektänderungen nach main zusammen.
- Vor neuen Builds aktuelle Zweige, parallele Arbeit, Versionspreset und tatsächlich verfügbare APKs prüfen. Der genannte Commit ist die datierte Referenz, keine automatische Wahl für zukünftige Arbeit.

## Bestehendes Produktionsprofil

[Cloud- und lokales Android-Profil](https://github.com/Ullmann27/Imperathen/blob/bd4b711560ca798d6163f2f30682d41ebef2606a/docs/engineering/CLOUD_ANDROID_PRODUCTION.md): `tools/ci/cloud_workflow.py` ist der gemeinsame Adapter, `tools/ci/bootstrap_local_android.py` der vorhandene Installer der gepinnten Toolchain. Die konkreten Parameter und vorhandenen Rezepte stammen aus dem tatsächlichen Produktcommit. Quell-/Ressourcenidentität, Import-, Funktions-, Bewegungs-, Signatur- und Herkunftsgates bleiben erhalten. Keine zweite konkurrierende Baupipeline für einen anderen Downloadhost anlegen.

Der geprüfte Stand verwendet Godot 4.7.2 und seine gepinnten Android-Werkzeuge. Ein QA-Kandidat besitzt die separate Kennung `at.heinz.imperathen.qa`; das ist kein Beleg einer mit der ursprünglichen Produktions-App kompatiblen Signatur. Eine reguläre Aktualisierung muss den vorhandenen ursprünglichen Produktionssignierer verwenden.

## Nachgewiesener Lauf und Grenzen

| Merkmal | Tatsächlicher Wert |
|---|---|
| Produktcommit | `bd4b711560ca798d6163f2f30682d41ebef2606a` |
| Bauanbieter / Job | GitLab, https://gitlab.com/Ullmann27/Imperathen/-/jobs/18493189240 |
| Paket | `at.heinz.imperathen.qa` |
| Bytes | 1158523435 |
| SHA-256 | `0733952b12a4facf6afea91e933f57ef80b2b24fc26d5fb472a7279297ac142e` |
| Veröffentlichung | GitLab Generic Package Registry; tatsächliche APK vollständig unabhängig zurückgelesen |
| Spätere Jobprobleme | Nachgelagerte Rotation und zusätzliches übergroßes Job-ZIP scheiterten |

Der Job ist deshalb nicht insgesamt grün. Seine vorher vollständig erzeugte, veröffentlichte und unabhängig zurückgeprüfte QA-APK bleibt ein tatsächlicher Testkandidat. 540 strenge Bewegungs-/Abdeckungsbefunde und die Fold7-Abnahme blieben offen. Keine Gesamtfreigabe und keinen Nullerstand behaupten. Der nachgewiesene Bau fand auf GitLab statt; Render ist durch diese Dokumentation nicht als tatsächlicher IMPERATHEN-Bauanbieter belegt.

## Download, Bestand und Wiederherstellung

Ein vorhandener verifizierter direkter Paketregister-Download wird benutzt, bevor eine neue Übertragung oder ein Neubau erwogen wird. Bei einer späteren Render-Übertragung unveränderte Originalbytes, genaue APK-Identität und vollständigen Rückdownload prüfen; keine LUMO-festgelegte Serverkonfiguration unverändert für IMPERATHEN verwenden.

Die bestehende Aufbewahrung über `config/apk-retention.json` und die zugehörigen Publisher bleibt maßgeblich. Fünf neueste verifizierte APK-Versionen behalten; eine alte Version erst nach bestätigter vollständiger neuer Auslieferung und unabhängiger Sicherung entfernen. Eine fehlgeschlagene Rotation wird separat gemeldet. Originalressourcen, Spielquellen, Zweige und Signierschlüssel bleiben erhalten.
