# Projektbezogenes APK-Profil: IMPERATHEN

Beobachtungsstand: 30.11.2026. Zusammen mit [dem verbindlichen gemeinsamen Standard](APK_PRODUCTION_AND_DELIVERY.md) verwenden.

## Repository-Identität

| Merkmal | Beobachteter Stand |
|---|---|
| GitLab-Projekt-ID | `89577832` |
| Dieses Repository | `Ullmann27/Imperathen` |
| Sichtbarkeit | `public`; bestehende Zugriffsregeln erhalten |
| Eigentümer-/Produktreferenz | [Ullmann27/Imperathen](https://github.com/Ullmann27/Imperathen) |
| Dokumentationsziel | `main`; keine automatische Behauptung des aktuellsten Produktstands |
| Basis vor Dokumentation | `e9e1bb16da02de9217e422fa013fdafdb5b80a80` |

Eigenständiges GitLab-Projekt mit CI-/Controllerbranches. Der beobachtete main enthielt vor dieser Dokumentation lediglich README.md.

## Tatsächlich geprüfter IMPERATHEN-Weg

- Produktquelle: `Ullmann27/Imperathen` auf GitHub, beobachteter Arbeitszweig `integration/github-gitlab-quality-local-apk-20261130`, Produktcommit `bd4b711560ca798d6163f2f30682d41ebef2606a`.
- Getrennte Baukontrolle: GitLab-Zweig `integration/github-gitlab-quality-r5-delivery-20261130`, Controllercommit `f88d3b1026958920cd92715b32c705a1ba88cceb`; [Job 18493189240](https://gitlab.com/Ullmann27/Imperathen/-/jobs/18493189240), Pipeline `3133151518`.
- Vorhandene Produktrezeptur: `.github/workflows/fold7-playable-snapshot.yml` im genannten Produktcommit; ARM64-QA-Kandidat `at.heinz.imperathen.qa`, Version `0.8.0-cloud-20261130.4`, Code `2026113004`.
- Tatsächliche APK: `IMPERATHEN-Fold7-TEST-bd4b7115.apk`, 1.158.523.435 Bytes, SHA-256 `0733952b12a4facf6afea91e933f57ef80b2b24fc26d5fb472a7279297ac142e`. Signaturzertifikat SHA-256 `bba738f28288ac4335f922e9e52f928b516478721fc74ff9a4c1068015f3e659`.
- [Öffentliches Herkunfts-/Readback-Manifest](https://gitlab.com/api/v4/projects/89577832/packages/generic/imperathen-qa-apk/bd4b711560ca798d6163f2f30682d41ebef2606a-18493189240/REGISTRY_MANIFEST.json). Vor erneuter Auslieferung die tatsächliche APK-URL vollständig prüfen.
- Der Bau und die technische APK-Prüfung bestanden. Der Gesamtjob blieb wegen nicht bestätigter anschließender Rotation fehlgeschlagen; der zusätzliche Job-ZIP-Upload scheiterte an HTTP 413. Die veröffentlichte APK wurde vollständig unabhängig heruntergeladen und geprüft.
- Keine bestätigte ursprüngliche Produktionssignatur und kein physischer Fold7-Test. 540 Bewegungs-/Abdeckungsbefunde blieben offen; `release_approved=false`. QA- und Produktionssignierer nicht verwechseln.

Diese Dokumentation verändert weder den genannten Produktbranch noch den Controllerbranch oder vorhandene APK-Bytes. Render ist der gewünschte Cloud-Weg; dieser konkrete Bau fand auf GitLab statt.

## Auslieferung und unabhängige Sicherung

Den vorhandenen autorisierten Build-/Artefaktspeicher verwenden; für Render Bau und Download getrennt nachweisen. Private Repositorypfade, Tokens, Kennwörter und private Downloadlinks nicht in öffentliche Übergaben kopieren. Den finalen einzelnen APK-Link erst nach vollständigem Rückdownload mit identischer Bytezahl und SHA-256 ausgeben.

Code Studio soll diese Repository-Identität unabhängig und historienerhaltend auf dem Handy sichern. Ob der Dienst auf dem Gerät läuft und alle LFS-/externen Assets erfasst, muss vor Ort nachgewiesen werden. Fünf aktuelle geprüfte APK-Versionen als vollständige Artefaktgruppen verwalten; Originalquellen, Historie und Signierschlüssel erhalten. Ein Dokumentationscommit richtet keine Synchronisierung ein und löst keinen APK-Bau oder Deploy aus.
