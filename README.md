# Rune Blót

Würfel-Roguelike im nordischen Setting: Odin blickt durch den Raben auf die Insel und lenkt sein Dorf auf Raubzug, nur über Würfel und Knochen, die er aufs Schlachtfeld wirft.

**Spielen im Browser:** https://xander2308.github.io/RuneBlot/

## Aktueller Stand: Würfel-Labor
- Terrassen-Insel mit Kollision, Wasser mit Schaum, Runenkreis, Truppen, Langschiff
- W4, W6, W8 und Knochen mit echter Physik (Jolt), Beutelwurf auf ballistischer Bahn
- Runenmagnet zieht fallende Würfel an, im Kreis zählt der Wert doppelt
- Zeitlupe für den letzten rollenden Würfel, Klack-Geräusche je Material

## Technik
- Godot 4.7, GDScript, Renderer „Compatibility“ (läuft im Browser)
- Jeder Push auf `main` baut automatisch den Web-Export und veröffentlicht ihn über GitHub Pages (`.github/workflows/deploy-web.yml`)
- Lokal öffnen: Godot 4.7 starten → Importieren → `project.godot` wählen
