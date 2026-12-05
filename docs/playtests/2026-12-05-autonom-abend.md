# Graybox 3 – selbstständige Session, 05.12.2026 (16–22 Uhr)

Auftrag von Alex (Playtest): viele Bugs, Kampfbeginn nicht gut, Map noch nicht perfekt, Kampf öde und unübersichtlich, Walk/Run schlecht. Ziel: so weit wie möglich selbst durchspielen, fixen und verbessern.

## Wie gespielt wurde

`tools/autoplay.gd` ist ein Bot, der Level 1 komplett spielt. Er nimmt alle 5 Hinterhalte mit, auch die Abstecher, dazu den großen Kampf, und nutzt Odin wie ein vernünftiger Spieler. Mit `-- no_odin` spielt er ohne Odin. Er meldet:

- hängende Anführer und Nachzügler;
- Figuren außerhalb des begehbaren Bodens;
- eine Kamera im Boden oder mit Klippe im Blick;
- fehlende Wege;
- zu lange Kämpfe;
- Niederlagen.

Bilder einzelner Momente machen die `tools/shot_*.gd`.

## Vom Bot gefundene und behobene Bugs

| Befund | Ursache | Fix |
|---|---|---|
| Bogenschütze bleibt an der Weide-Treppe 41 m zurück | Treppenzellen am Rand des Rasters galten als Klippe | Begehbarkeit prüft das Treppenband geometrisch |
| Kamera blickt durch die Klippe (Treppenfuß Weide) | – | Kamera schwenkt nach oben, bis die Sicht frei ist |
| Trupp erscheint nach einer Verfolgung in einer Sackgasse | Laufnetz-Insel | Prüfung der Verbindung zum Kampfbeginn, sonst Rückkehr dorthin |
| Krieger nach dem Kampf im Felsen / über der Kante | Standplätze aus dem Getümmel ungeprüft | Jeder Platz wird geprüft, sonst neben dem Anführer |
| Dach verdeckt den ganzen Kampf am Steg | Häuser ohne Durchsicht | Häuser, Palisade, Felsen werden durchsichtig, ein Haus im Weg als Ganzes |
| Begleiter hängt hinter Zaunecken | – | automatisches Sammeln, sonst holt er außer Sicht auf |

## Verbesserungen

- **Walk/Run:** Die Schrittlängen der Clips sind gemessen. Gehen und Rennen laufen phasengleich und werden nach dem echten Tempo überblendet. Ein Test misst das Fußrutschen. Dazu Phasen-Versatz zwischen den Figuren und leichtes Lehnen in Kurven.
- **Kampfbeginn:**
  - Schlachtreihe zum Feind.
  - Zeitlupen-Moment mit Holzbanner und rotem Rand.
  - Die Kamera gleitet.
  - Jeder startet, wo er steht, und geht auf seinen Platz.
  - Gegner brechen mit Staubwolke aus dem Gelände.
  - Welle 1 des großen Kampfs wartet sichtbar an den Feuern.
- **Kampf:**
  - Paket A und Teile von Paket B aus `design/einheiten-mechaniken.md`.
  - Zweikämpfe statt Knäuel.
  - Sichtbare Pfeile, Treffer beim Einschlag.
  - Zustände als Zeichen statt Text.
  - Gunst-Zahlen bei Kills.
  - Kurzer Hit-Stop.
  - Kamerawackeln.
  - Auto-Zoom nach Ausbreitung.
  - Echte Effekte für Odins Kräfte.
- **Schwierigkeit (mit dem Bot):**
  - Ohne Odin kosten Hinterhalte Krieger, der große Kampf geht verloren.
  - Mit Odin sind die Hinterhalte gut machbar, der große Kampf ist mit Verlusten gewinnbar.
- **Map:**
  - Hinterhalte unmarkiert (Taste M zum Testen).
  - Raben an den Abstechern.
  - Wegweiser an den Abzweigungen.
  - Leuchtfeuer am Ziel.
  - Keine Bäume zwischen Kamera und Weg.
  - Weidezäune fest, mit Toren.
- **Stimmung:**
  - Bewegtes Meer.
  - Wolkenschatten.
  - Kühler Dunst am Abend (Desktop).
  - Browser-Renderer angeglichen.
- **Rahmen:**
  - Ziel-Text zum Start.
  - Gunst-Ring auch beim Laufen.
  - Abschluss-Tafel am Ziel.

## Zweiter Block (ab 18:40)

- **Ton:**
  - Alles ist selbst synthetisiert (`tools/synth_sfx.py`, ohne Samples).
  - Effekte: Treffer auf Metall, Fleisch und Pfeil, Hiebe, Bogen, Bolzen, Sterben, Odins drei Kräfte, Feuerpfeile, Galdr, Berserker-Hieb, Horn und Trommel beim Hinterhalt, Tor, Beute, Sieg und Niederlage.
  - Atmosphäre: Wind, Meer, Lagerfeuer und Schritte bei jedem Fußaufsatz (Kontaktphasen gemessen).
  - Kriegstrommeln mit Bordun, solange ein Kampf läuft.
  - Gleiche Sounds im selben Moment werden ausgedünnt.
  - **Nicht nach Gehör abgemischt.**
- **Kampf lesbarer:**
  - Mehrere Angreifer umstellen einen Gegner, statt sich anzustellen.
  - Funken bei Eisen auf Eisen.
  - Getötete fliegen vom Schlag zurück.
  - Der letzte Kill läuft in Zeitlupe.
  - LP-Balken nur nach einem Treffer (2,5 s) oder unter der Hälfte.
- **Gang:** In Bewegung halten die Arme die Bereitschaftshaltung. Schild und Schwert werden getragen, nicht wie beim Sprinter gepumpt. Kontaktbogen per `tools/shot_gait.gd`.
- **Map:**
  - Felsen sind jetzt Steine: flache Basis, Spaltfläche, Moos oben.
  - Der Schlamm des Lagers hat einen ausgefransten, zertrampelten Rand statt einer weichen Scheibe.

- **Berserker:** In den letzten 0,9 s seines Ausholens springen Kämpfer aus dem roten Kreis. Schildträger bleiben stehen und halten dagegen.
- **Meer:**
  - Tieferes, ruhigeres Blau mit einem Türkisstreifen über dem Schelf.
  - Die Langschiffe schwimmen wieder auf dem Rumpf. Vorher ragten nur Segel und Steven aus dem Wasser.
  - Dunkle, nasse Seefelsen.
- **Browser:** Pfützen im Lagerschlamm wirken nass statt wie schwarze Löcher.

## Entscheidungen, die ich getroffen habe

- Die Insel-Gegner sind zäher als auf dem Graybox-2-Feld (LP ×1,1, Schaden ×1,25). Beim großen Kampf sind es LP ×1,0 und Schaden ×1,1, weil dort schon die Überzahl wirkt.
- Hinterhalte sind unmarkiert, damit sie überraschen. Die drei Abstecher lockt je ein Rabe.
- Ein festhängender Begleiter wird nach 9 s außer Sicht nachgezogen.
- Mechaniken gelten nur auf der Insel. Graybox 2 bleibt der unveränderte Vergleich, bekommt aber die neuen Effekte für Odins Kräfte.

## Offen / bekannte Lücken

- **Ton nicht gehört:** Pegel und Klangfarbe sind nur am Spektrum geprüft. Alex' Ohr muss entscheiden. Echte Aufnahmen kommen später.
- Der Bot fand einmal die Völva oben an der Westtreppe (−40,7 / 11,1) hängend. Der Navigationspfad existiert. Sie klemmt wohl am Rand der Treppe an der Klippe. Ursache: Außer Sicht des Anführers bleibt ein Begleiter stehen, und das Sammeln griff erst nach 3 s. **Behoben:** Es greift jetzt nach 1 s, sie läuft die Treppe hinunter. Test vorhanden.
- Am Tor (Berserker) schwanken die Verluste stark: Je nach Lauf überleben 3 bis 7 von 8, weil das Umstellen mehr Leute in seinen Rundumschlag bringt.
- Die Odin-Nutzung des Bots ist grob. Die Schwierigkeit sollte ein Mensch gegenprüfen.
- Im Browser wirken die Figuren bei Abendlicht etwas dunkel.
- Map-Design: Alex' Kritik ist noch nicht konkret. Welche Stellen stören?
- Offene Entscheidungen: Mut des Jarls, Beutel als Deck, neue Einheiten.
