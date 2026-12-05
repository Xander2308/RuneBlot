# Graybox 3 · Schritt 1 – Insel begehbar

**Ziel:** Level 1 als begehbare Insel (Struktur nach Alex' Referenz). Die Bande läuft vom Dorf links zum Dorf rechts. Die Kamera zoomt stufenlos von der Insel bis zur Kampf-Nahaufnahme.

**Entscheidungen (Alex, 05.12.):**
- Start im Dorf links, Ziel im Dorf rechts, großer Kampf auf dem Plateau in der Mitte.
- Kleine Hinterhalte überall, **jeder nur einmal**. Abstecher sind optional, zum Grinden von Gunst und Items.
- Look: Abenddämmerung wie die Benchmark (Kampf-Nahaufnahme). Struktur wie in der Referenz, darf sich mit gutem Grund ändern.

**Output Schritt 1:**
- Insel mit Meer, Klippen, Terrassen, Holztreppen, Wegen, Fluss mit Brücke, Plateau mit Palisade, Steg und 2 Dörfern als Platzhalter.
- Die Bande aus Graybox 1 (Bewegung unverändert) mit echten Modellen und Lauf-Animation.
- Hinterhalt-Punkte und der Mittelkampf sind nur markiert.

**Nicht in Schritt 1:** Kämpfe, Beute, echte Häuser, Tiere, Schiffe.

## Architektur
- **Bewegung bleibt flach** (Graybox-1-Simulation in XZ). Die Höhe ist rein visuell: Figuren und Kamera lesen `walk_height(x, z)`.
- **Klippen, Wasser und Inselrand** werden zu unsichtbaren Sperren (Physik-Layer 1, Kästen aus Zeilen-Läufen nicht begehbarer Zellen). Die Pfadfindung wird daraus gebacken.

## Dateien (`prototypes/graybox_03_island/`)
- `island_layout.gd` (IslandLayout): Formen → Höhenraster (1 m), `height`, `walk_height`, `walkable`, Oberflächen-Maske, Wegpunkte, Hinterhalte
- `island_world.gd` (IslandWorld): Gelände-Mesh (facettiert), Boden-Shader, Meer (Low-Poly-Wasser mit Schaum), Sperren, Navigation, Treppen, Brücke, Palisade, Dorf-Platzhalter, Bäume, Marker, Licht
- `island_camera.gd` (IslandCamera): folgt dem Anführer. Zoom 0 = Nahaufnahme (wie BattleCamera), 1 = ganze Insel.
- `troop_skin.gd` (TroopSkin): CharFactory-Modelle auf die Bande, idle/run nach Tempo, Höhe aus dem Layout
- `island.gd` + `island.tscn`: verdrahtet alles. Tasten wie in Graybox 1, Mausrad zoomt, Esc → Menü.

## Tests (`tests/test_island.gd`)
- Start, Ziel und alle Hauptweg-Punkte sind begehbar.
- Die Navigation findet einen Weg vom Start bis zum Ziel.
- Klippe und Wasser sind gesperrt.
- Die Brücke ist begehbar, ihre Höhe liegt über dem Wasser.
- Die Kamera-Distanz bei Zoom 0 liegt unter 14 m, bei Zoom 1 sieht sie die ganze Insel.
