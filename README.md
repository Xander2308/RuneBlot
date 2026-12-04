# Rune Blót

Würfel-Roguelike im nordischen Setting: Odin blickt durch den Raben auf die Insel und lenkt sein Dorf auf Raubzug, nur über Würfel und Knochen, die er aufs Schlachtfeld wirft.

**Spielen im Browser:** https://xander2308.github.io/RuneBlot/

## Graybox 2 – Odin-Moment
Feste Kampfszene: Deine Truppe kämpft automatisch gegen 7 Gegner und einen Berserker (ohne Odin verliert sie knapp). **Frage:** Ist Odins Eingriff ein Highlight?

**Steuerung:** Leertaste Odin-Moment (Zeitlupe, 8 s) · 1/2/3 Kraft (Blitz, Wurzeln, Walküren) – Würfel fallen automatisch, Ziel automatisch · N Neustart · Esc Menü

**Worauf achten:** Ist der Moment ein Highlight? Fühlt sich das 8-Sekunden-Fenster gut an, trägt die Kamerafahrt? Liest du die Kombo in der Schale sofort? Macht Odin den Unterschied?

## Graybox 1 – Bewegung
Ein grauer Testaufbau, der nur eine Frage beantwortet: **Fühlt sich das Steuern der Truppe smooth an – und welche Folge-Logik erzeugt die schönste Gruppendynamik?** Kein Kampf, kein Odin, keine Grafik.

**Steuerung:** WASD bewegen · 1 Feste Formation · 2 Elastisches Netz · 3 Schwarm · F Formationsform (Keil/Linie/Kreis) · R Sammeln · Tab Regler · Mausrad Zoom

**Worauf achten:**
- Fühlt sich der Anführer direkt und smooth an?
- Welcher Modus wirkt am meisten wie eine Bande?
- Wie verhalten sie sich am Engpass, auf der Brücke, in der Kurve?

Gute Reglerwerte über „Werte kopieren“ (im Tab-Panel) festhalten.

Spiel-Brief: `design/game-brief.md` · Plan: `docs/superpowers/plans/` · Das frühere Würfel-Labor liegt weiter unter `scripts/` und `scenes/`, ist aber nicht mehr die Startszene.

## Technik
- Godot 4.7, GDScript, Renderer „Compatibility“ (läuft im Browser)
- Jeder Push auf `main` baut automatisch den Web-Export und veröffentlicht ihn über GitHub Pages (`.github/workflows/deploy-web.yml`)
- Lokal öffnen: Godot 4.7 starten → Importieren → `project.godot` wählen
- Tests: `godot --headless --fixed-fps 120 --path . -s tests/run_tests.gd`
