# Changelog

## Unreleased

- Distanz der K.-o.-Phase auch während des Turniers änderbar (Turnierleitung und Turnier-Übersicht → „Distanz K.-o.-Phase“): gilt für neue K.-o.-Spiele und für laufende K.-o.-Spiele, solange noch niemand die neue Leg-Zahl erreicht hat. Gruppenspiele bleiben unverändert.

- Ungleich große Gruppen (z. B. 7 Teams: 4er- und 3er-Gruppe, alle kommen weiter): Bei gleichem Tabellenplatz geht die größere Gruppe vor. Der Sieger der 4er-Gruppe bekommt damit immer das Freilos im Viertelfinale, der Sieger der 3er-Gruppe spielt gegen den Letzten der 4er-Gruppe. Die Turnierbaum-Vorschau zeigt das schon während der Gruppenphase („Gruppe A · Platz 1“ mit Freilos).

- Neues Design im Stil der HSG Wolfen 2000 (Standard für alle Geräte): Navy und Gelb wie auf der Vereinswebseite, Überschriften in Oswald, Text in Inter, Wappen auf Anmeldung und Dashboard, Kopfzeilen mit gelber Linie, Abschnittsüberschriften mit gelbem Balken. App-Name und Symbol (Startbildschirm/Favicon) mit Wappen. Unter Einstellungen → Darstellung → Stil lassen sich weiterhin „Standard“ und „Glas“ wählen.
- Turnierleitung (eigene Seite, für Admins und Turnierleitung): Kennzahlen (laufen, zu prüfen, warten, fertig, freie Boards), Ergebnisse bestätigen (einzeln oder alle), alle Boards mit Live-Restpunkten und Legs, Spiel an freiem Board starten, Warteschlange der nächsten Begegnungen mit Hinweis, wer gerade spielt. Erreichbar über Dashboard → „Turnierleitung“, im Turnier über „Turnierleitung öffnen“ oder das Symbol oben rechts. Auf Tablet/PC zweispaltig.

- Testturnier zum Ausprobieren: Turniere → ⋮ → „Testturnier anlegen“ (Admin). Legt ein öffentliches Turnier mit 6–32 Testspielern, wählbarem Modus und 1–6 Boards an und startet die ersten Spiele. Im Tab „Spiele“ spielt die Simulation alle Partien Aufnahme für Aufnahme (Langsam/Normal/Schnell) und bestätigt die Ergebnisse. Gibt man an einem Board selbst ein, übernimmt man dieses Spiel.
- Boards automatisch belegen (beim Anlegen standardmäßig an, in der Dartboards-Karte umschaltbar): Nach jedem bestätigten Ergebnis startet am frei gewordenen Board sofort das nächste Spiel (bei Gruppen nur Spiele der eigenen Gruppe), die Tablets schalten automatisch um. Button „Freie Boards jetzt belegen“.
- Papierkorb und Testturnier liegen in der Turnierliste im ⋮-Menü.

- Liga + K.-o. in Gruppen: Beim Auslosen „Liga-Gruppen“ wählen (z. B. 2 Gruppen). In jeder Gruppe spielt jeder gegen jeden – jede Gruppe an ihrem eigenen Board –, danach kommen alle weiter und der K.-o.-Baum wird gruppenübergreifend nach Platz und Punkten gesetzt (Gruppensieger gegen Gruppenletzte).

- Eintragen ohne Konto: Bei öffentlichen Turnieren kann die Leitung „Eintragen ohne Konto erlauben“ einschalten (beim Anlegen standardmäßig an). Spieler öffnen den Turnierlink/QR-Code, tippen „Ohne Konto eintragen“ und geben nur ihren Namen ein. Technisch: anonyme Firebase-Sitzung, Teilnehmer-ID `guest_<uid>`, pro Sitzung genau ein Eintrag; die Firestore-Regeln prüfen ID, Namenslänge (2–30), Anmeldephase und Freigabe. Gäste sind in der Teilnehmerliste markiert und können von der Leitung entfernt werden.
- Legs-Auswahl verständlicher: „First to 4 (Best of 7)“ statt nur „Best of 7“; im Feld kurz „First to 4“. Neuer Test spielt den kompletten Ablauf Liga (genau 3 Legs) → Setzung 1. gegen Letzten → K.-o. bis zum Finale durch.

- Gruppen mit eigenem Board: Bei mehreren Gruppen zeigt die Übersicht jede Gruppe mit ihren Spielern und ihrem Board (Gruppe A → Board 1, Gruppe B → Board 2 …). Der Spielplan ist nach Gruppen getrennt, die Board-Zuweisung legt Gruppenspiele nur auf das Board der eigenen Gruppe. Im Auslosungsdialog lässt sich die Anzahl der Gruppen direkt wählen.

- Turnierbaum-Vorschau im Spielplan bei Gruppen- und Liga-Turnieren (Platzhalter bis zum Ende der Gruppenphase).
- Dropdown-Menüs im Glas-Look sind jetzt deckend.

* **Neuer Turniermodus „Liga + K.-o. (alle kommen weiter)“:** Jeder spielt gegen jeden (Standard: immer 3 Legs pro
  Spiel, Sieger nach Legs; Wertung nach Punkten, dann Leg-Differenz). Danach kommen alle weiter, und der
  K.-o.-Baum wird automatisch nach der Tabelle gesetzt – der Erste spielt gegen den Letzten, der Zweite gegen
  den Vorletzten usw. (Freilose für die Bestplatzierten). Legs für Liga und K.-o. sind getrennt einstellbar.

* **Glas-Stil ist jetzt Standard** auf Geräten ohne gespeicherte Auswahl (die Darstellung wird pro Gerät gespeichert;
  wer „Standard“ bewusst gewählt hat, behält ihn).

* **Gruppenphase mit fester Legs-Anzahl:** Neue Option „Immer 3/5/7 Legs spielen (Sieger nach Legs)“ – das Match
  endet erst nach der festen Anzahl Legs (auch bei 2:0 wird das dritte gespielt); Sieger ist, wer mehr Legs hat.
  Die Gruppenphase wertet nach Punkten (Sieg = 2) und Leg-Differenz.
* **Alle kommen weiter:** Qualifikanten je Gruppe „Alle“ und „Eine Gruppe (alle)“ – danach wird der K.-o.-Baum
  automatisch nach Tabelle gesetzt (1. gegen Letzten, 2. gegen Vorletzten …, Freilose für die Bestplatzierten).
* **Glas-Stil** (Einstellungen → Darstellung → Stil → Glas): durchscheinende, unscharfe Flächen mit
  Lichtrand und Schatten auf farbigem Hintergrund, passend zu Farbthema und Hell/Dunkel; gilt für Karten,
  Navigation und Scoreboard. Dialoge und Menüs bleiben für die Lesbarkeit nahezu deckend.
* **Arena-Layout** (Scoreboard-Layout „Arena“, angelehnt an Turnier-Scoreboards im Stil von Autodarts): breite
  Spielerzeilen mit großen Restpunkten, Leg-/Satz-Kästchen, Dart-Feldern der Aufnahme und Checkout-Leiste.
* **Animationen:** Banner bei 180, Bust, Checkout, Leg- und Matchgewinn (Konfetti), Wackeln bei Bust,
  Aufblitzen bei Punkteänderung, weicher Spielerwechsel; sie laufen auf allen Geräten, die das Spiel ansehen,
  und lassen sich abschalten.

* **Gruppenphase mit weniger Legs als die K.-o.-Phase:** Bei „Gruppenphase + K.-o.“ lässt sich die Legs-Anzahl
  (Best of 1/3/5/7) für die Gruppenphase getrennt festlegen – beim Anlegen und bis zur Veröffentlichung der
  Auslosung auch nachträglich („Legs ändern“). Jedes Gruppenspiel startet automatisch mit dem Gruppenformat,
  K.-o.-Spiele mit dem Turnierformat.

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
