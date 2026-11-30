# Nativer Run-Reichweitenzeuge – 30.11.2026

Der unveränderte vollständige Produktionsrecorder reproduziert die Run-Loop-Naht **72,311535 mm bei unveränderter 30-mm-Grenze**. Der zusätzliche Zeuge liest nach demselben nativen `skeleton_updated` nur die tatsächlichen Ziele, finalen Knochenposen, Kontakte, Recoverywerte und das Becken. Er verändert weder Originalrecorder noch Laufzeit oder Grenzwerte.

Alle neun Originalkommandos wurden ausgeführt. Die 31 protokollierten Run-Frames55–85 enthalten den problematischen Wrap72→73 und seine vier Posen71–74. Der Diagnoseprozess endet0, weil die Aufzeichnung vollständig ist; das ist ausdrücklich **kein bestandener Looptest**.

## Beobachtete Ursache und getrennter Kandidat

Das Maximum stammt von `Shin_L`. In den ersten drei Posen bleibt Hüfte→Knöchel bei etwa0,813737m, genau der bestehenden echten Kettenlänge0,818737m abzüglich5mm Reichweitenreserve. Die Kniebeugung bleibt12,67°. Die vierte Pose verlässt den Clamp und erreicht32,66° Beugung. Die Fußnaht selbst ist nur22,65mm.

Der Sollzielzeuge zeigt am linken Fuß eine zusätzliche Recovery-Hubspitze:22,04→38,36→28,42mm, während die originale Schwunghebung3,20→14,30→28,44mm steigt. Beim Übergang fällt die gewünschte Zielhöhe9,91mm. Zugleich steigt die animierte Hüfte. Der Ziel-Clamp wächst bis18,52mm und endet anschließend; das erzeugt die starke Knieableitung. Der Beckenoffset ist in diesem Fenster nur etwa1–2mm, keine plötzlich große neue Absenkung. Alle ungerundeten Werte stehen im vollständigen Rohbericht.

Die vorhandene vertikale Erreichbarkeitsrechnung berücksichtigt bisher nur `locked` Beine, obwohl auch freie geführte Ziele mit IK-Gewicht1 wirken. Als getrennte Hypothese wird genau diese Bedingung auf alle gültigen geführten Ziele erweitert. Reachreserve, maximaler Beckendrop, Loop- und Kontaktgrenzen bleiben unverändert. Dieser Beleg erklärt keinen ungetesteten Kandidaten für repariert; dessen tatsächlicher Vergleich folgt separat.

## Unveränderte Produktionsquellen und Nachweis

[summary.json](summary.json) enthält die tatsächlichen Quellhashes, CLI-Reichweite, Fehlerwerte und Dateiprüfsummen. [v7_reach_witness.json.gz](v7_reach_witness.json.gz) enthält sämtliche ungekürzten Originalmessungen und zusätzlichen Soll-/Istwerte. Der JSON-SHA256 nach Dekompression ist `d8ac7acaa43327136e12dc363dc6a9674d86f047ec3bb150b451de97db9fbed2`, Größe1.718.421Bytes; gzip-SHA256 `b61e980e0c42b71fb9bbb1b325c5307b11e7bb9921a6d4036a8674aaa722f8c2`, Größe291.450Bytes.

Die zwei Diagnosequellen sind unter `witness_source/` unverändert gesichert. Zur Wiederholung in der bereits original importierten isolierten Fixture werden sie nach `tests/diagnostics/` kopiert. Der konkrete native Aufruf steht in `v7_reach_witness.start.json`. Kein neuer Assetimport und keine Simulation von Produktionsposen waren erforderlich. Das vollständige Log enthält Godot-Warnungen zu künftigen BlendSpace-Punktnamen, keine Script-/Enginefehler.

Die vorhandenen positiven und negativen arithmetischen Loopkontrollen bleiben Bestandteil des ursprünglichen69-Punkte-Tests. Keine Qualitätsschwelle oder Messdefinition wurde geändert.
