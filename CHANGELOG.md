# Changelog

## Unreleased

* **Neues Eingabe-Interface beim Spiel:** Scoreboard und Eingabe passen auf Handy, Tablet und Desktop ohne
  Scrollen auf einen Bildschirm (Handy hochkant: kompaktes Scoreboard oben mit fester Höhe, Eingabe darunter;
  Tablet quer: Scoreboard links, Eingabe rechts). Aufnahme-Leiste mit den drei Darts, Summe und Rest,
  nummerierte Treffer-Marker auf der Dartscheibe, feste Tasten für Miss, 25 und Bull, Zifferntasten und
  Dart-Tasten füllen den Platz. Sehr niedrige Bildschirme (Handy quer) fallen auf eine scrollbare Ansicht zurück.
* Korrektur: Auswahlfelder in „Neues Spiel“, Anmeldung und Turnier-Dialogen liefen auf schmalen Handys über.

* **Darstellung** (Einstellungen → Darstellung, pro Gerät gespeichert): vier Farbthemen (Grün, Blau, Rot, Gold),
  Hell/Dunkel/System, drei Scoreboard-Layouts (Klassisch, Kompakt, Breitbild; Schnellwechsel im Menü der
  Spielansicht), Live-Spiele als Raster mit mehreren Boards nebeneinander, Animationen abschaltbar.
* Moderneres Scoreboard: Verlaufskarten mit Leuchtrand für den aktiven Spieler, weich zählende Restpunkte,
  Effekt-Plaketten bei 180, 140+, Checkout und Bust, stabile Avatar-Farbe je Spieler.

## 0.1.0

Erste Version – Phasen 1–6 als lauffähiger, getesteter Code:

* **Phase 1** Grundsystem: Flutter-Projekt (Android, iOS, Web, Windows, macOS, Linux), responsive Navigation,
  dunkles Design, Firebase-Anbindung (Auth, Firestore) mit Demo-Fallback, Rollenverwaltung.
* **Phase 2** Spielverwaltung: 301/501/701/1001, Legs und Sätze, Eingabe pro Dart (Scheibe/Tasten) und per Summe,
  Live-Scoreboard, TV-Modus.
* **Phase 3** Checkout-System: regelbasierter Rechner, Varianten, Double-/Master-/Single-Out-Validierung,
  Checkout-Statistiken.
* **Phase 4** Turniere: Anmeldung, Auslosung (prüfen/tauschen/veröffentlichen), Gruppenphase, K.-o., Turnierbaum,
  automatischer Rundenfortschritt.
* **Phase 5** Statistiken und Spielerportal: Profile, Ranglisten, Historie, Live-Statistiken.
* **Phase 6** Double Elimination, Schweizer System, Cricket, Around the Clock, Training, TV-Modus, QR-Einladung.
* Security Rules (Emulator-getestet), Cloud Function mit Regel-Port (Paritätstests), GitHub-Actions-Workflows.
