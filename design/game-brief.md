# Game Brief: RuneBlót

*Stand: 04.12.2026 · Status: Entwurf zur Freigabe. Markierungen: *(Vorschlag)* = von Claude ergänzt, nicht von Alex gesagt.*

## In deinen Worten
- „ich habe diese kleine truppe von wikingern (verschiedene klassen, verschiedne charactere). diese manövriere ich durch eine welt. das muss sich schon mal richtig smooth anfühlen. steuer ich den anführer und die truppe folgt in gewissen formationen. kann es ein bisschen freier sein mit einer kleinen schwarm logic. so gedanken würde ich gerne testen. es soll eine schöne gruppendynamik entstehen, ich denk da an diablo 4."
- „Diese Truppe wird dann überfallen oder stößt auf gegnerische truppen und kann erst mal selbständig kämpfen. ich kann natürlich am start der Reise einfluss auf die truppe nehmen, aber dann kämpfen sie erst mal alleine. Dann der Spannende Moment. Odin greift in den Kampf ein."
- „im finalen game auch bootsfahren durch wälder schleichen und geheimwege mit versteckten gegenständen … ein kleines diorama auf dem krasse sachen passiert. Odin schaut sich das an und macht was ein gott eben so macht, er hilft einer seite den sieg davon zu tragen."
- „Ich will auf knopfdruck in den Zeitlupen modus wechseln. Der Modus ist Odin (für ihn ist halt alles Zeitlupe) … mit bisschen chromatic abration am rand."
- „odin sollte wie superkräfte haben die sich aus der nordischen mythologie speisen … kann man aber skillen und enden mit Ragnarok … ein verheerender meteoriden schauer."
- Szene: Berserker holt aus → Odin-Modus → eine von 3 vorausgewählten Fähigkeiten (Blitzschlag) → kleine Holzschale rechts, eigene Würfel droppen hinein (Runentafeln, Knochen, Münzen, geschnitzte Würfel; manche Seiten verzaubert) → Schaden 5, Multiplikator-Knochen übereinander = x3, Münze gibt Range-Bonus → Zeitlupe löst sich, Blitz stunnt und schadet.
- Korrektur zu Diablo 4: „ich meinte eher so eine art flexibles unsichtbares netz. eher wie so eine art schwarm"
- „jede attacke hat ja schon schaden von haus aus und das ist eben das quentchen glück was man dann ab und an braucht." (kein Nachwerfen)

**Pitch:** Führe eine kleine Wikinger-Bande über ein Diorama – und greif als Odin in Zeitlupe mit Götterkräften und einem Beutel voller Runen, Knochen und Münzen in ihre Kämpfe ein. *(Vorschlag)*

**Genre:** Squad-Abenteuer / Action-Roguelite mit Beutel-Builder (wie ein Deckbuilder, nur mit Wurfteilen). *(Vorschlag)*

**Steuerung:** WASD = Anführer, Truppe folgt · eine Taste = Odin-Modus (Zeitlupe) · Maus = Kraft wählen. Desktop zuerst, Gamepad später. *(Vorschlag für die Belegung)*

**Hooks:** 1) Odin-Modus: Zeitlupe, Kraft wählen, Beutel fällt in die Holzschale, Kombos aus der Lage der Teile. 2) Der Beutel als Deck: Teile sammeln, verzaubern, eigene Kombos bauen.

## Pillars *(Vorschlag, aus deinen Aussagen abgeleitet)*
1. **Lebendige Bande** – die Truppe bewegt sich smooth und wirkt wie Charaktere, nicht wie Einheiten.
2. **Göttlicher Eingriff** – Odins Eingreifen ist der Höhepunkt: wuchtig, kampfentscheidend, nie Dauerbetrieb.
3. **Diorama-Abenteuer** – kleine Welt, auf der krasse Sachen passieren; jede Map ist eine Reise.
4. **Klein, süß, brutal** – liebevolle Figuren, martialische Kämpfe.

## Look und Referenzen
- Look: Low-Poly-3D-Diorama; Richtung Bad North / Over the Hill, Figuren liebevoll wie bei Wanderburg; Odin-Modus mit Zeitlupe, entsättigt, chromatische Aberration am Rand.
- Referenzen: Dicey Dungeons / Balatro (Zufall erzeugt Kombos), Bad North (Diorama, Truppen).
- Ansicht: 3D · Kamera schräg von oben, folgt dem Anführer.
- **In den Grayboxes: keine Grafik** – Kapseln und Blöcke, Klassen nur über Farbe/Form.

## Kern-Loop
- **Sekunden:** Truppe steuern → Begegnung → Truppe kämpft selbst → im richtigen Moment Odin-Modus: Kraft wählen, Beutel werfen → Entladung.
- **Map:** von der eigenen Stadt zur gegnerischen, mehrere Begegnungen, Funde unterwegs.
- **Run:** Beutelteile sammeln und verzaubern, Kräfte skillen bis Ragnarök.

## Odin-Modus (Regeln, Stand heute)
- Wechsel per Knopfdruck in die Zeitlupe. 3 Kräfte sind vor der Reise ausgewählt.
- Jede Kraft hat **Grundwirkung**; der Beutelwurf gibt nur **Bonus** (Schaden, Multiplikator, Reichweite, …). Kein Nachwerfen.
- Beutelteile: geschnitzte Würfel, Runentafeln, Knochen, Münzen; Seiten können verzaubert sein. Die Lage zählt (z. B. gestapelte Knochen = Multiplikator). Echte Physik, aber jede Kombo wird in der Schale sofort lesbar angezeigt. *(Vorschlag)*
- Kräfte aus der nordischen Mythologie in drei Ästen (Zorn, Schutz, List), Abschluss Ragnarök. Liste noch offen.
- **Entschieden (04.12.2026):** Variante C – Zeitlupe (~2 %) mit Gunst-Sanduhr; Details siehe Graybox 2.

## Ziel und Scheitern
- Ziel einer Map: die gegnerische Stadt erreichen und einnehmen. Run: bis zum finalen Ziel kommen. *(Vorschlag)*
- Scheitern: die Truppe fällt. *(Vorschlag)*

## Features (Prototyp-Umfang, nicht Endspiel)
- [ ] Truppensteuerung mit Gruppendynamik
- [ ] Autokampf der Truppe gegen Gegnergruppen
- [ ] Odin-Modus mit 3 Kräften und Beutelwurf
- [ ] Beutel mit 4 Teilarten und ersten Verzauberungen
- [ ] Eine Map von Stadt zu Stadt mit mehreren Begegnungen
- [ ] Beute zwischen Begegnungen (neue Teile / Verzauberungen)

## Systeme
- Truppensteuerung · in the slice
- Autokampf · thin stand-in (ab Graybox 2)
- Odin-Modus + Beutel · in the slice (Graybox 2)
- Kräfte-Skilltree bis Ragnarök · later
- Vorbereitung vor der Reise (Trupp, Kräfte, Beutel wählen) · later
- Bootsfahren, Schleichen, Geheimwege · later
- Odins Höhle / Hub, Meta-Progression · later

## Behalten
- Truppenbewegung fühlt sich gut an (Graybox 1, 04.12.2026) · Werte: `prototypes/graybox_01_movement/tuning.gd`
- Im Stehen: feste Plätze, langsames Umschauen · R = Sammeln, auf dem kürzesten Weg zurücklaufen (kein Springen)

## Vermeiden
- Nachwerfen / Pech wegretten – der Bonus ist das Quäntchen Glück.
- Zappeln im Stehen, Figuren, die durcheinanderlaufen, Teleportieren beim Sammeln.
- Odin als Dauerbetrieb.
- Große Builds, die viele Fragen auf einmal beantworten.
- Zusammengewürfelt wirkende Assets.

## Bewusst nicht jetzt
- Höhle/Hub, Heimatdorf, Ausrüstung, Skilltree, Meta-Progression, Boot/Schleichen/Geheimwege, Grafik, Sound, Handy-Steuerung.

## Bau-Reihenfolge
1. **Graybox 1 – Bewegung** (siehe unten).
2. **Graybox 2 – Odin-Moment:** feste Kampfszene, Autokampf, Berserker holt aus, Zeitlupe, 3 Kräfte, Schale mit 4–5 Teilen, Kombo-Anzeige, Entladung.
3. Bewegung + Begegnung + Odin verbinden; Odins Eingriffs-Limit entscheiden.
4. Eine Map Stadt → Stadt.
5. Beute und Beutel-Progression.
Erst danach: Look, Vorbereitung, Höhle, weitere Systeme.

---

## Graybox 1 – Bewegung

**Frage:** Fühlt sich das Steuern der Truppe smooth an – und welche Folge-Logik erzeugt die schönste Gruppendynamik?

**Inhalt**
- Eine Graybox-Fläche in Diorama-Größe mit Testzonen: offenes Feld, Baumgruppe (Blöcke), Engpass zwischen Felsen, schmale Brücke, enge Kurve.
- Truppe aus 8 Figuren (Kapseln): Anführer deutlich markiert; Klassen per Farbe: Schildträger, Krieger, Bogenschützen, Magier. *(Klassen als Vorschlag)*
- Steuerung: WASD bewegt den Anführer; Kamera schräg von oben folgt weich; Mausrad zoomt.
- **Drei umschaltbare Folge-Modi** (Tasten 1–3), damit du direkt vergleichen kannst:
  1. **Feste Formation** – Keil / Linie / Kreis (Taste F wechselt die Form).
  2. **Elastisches Netz** – jede Figur ist unsichtbar mit ihren Nachbarn und dem Anführer „verfedert“: das Netz dehnt sich, staucht sich an Engstellen und schnappt zurück. *(Alex' Bild vom flexiblen unsichtbaren Netz – Hauptkandidat)*
  3. **Schwarm** – freie Schwarm-Logik: zusammenhalten, Abstand wahren, gleiche Richtung, dem Anführer folgen.
- Charakter: Klassen unterscheiden sich leicht in Tempo und Abstand (Schildträger eher vorn, Bogenschützen hinten), kleine Zufallsvariation; steht der Anführer, sammelt sich die Truppe und schaut sich um.
- **Live-Regler** (Panel ein/aus mit Tab): Tempo, Trägheit, Abstand, Formationsbreite, Netz-Spannung, Schwarm-Stärke – damit wir gute Werte zusammen festnageln.

- Hindernisse *(Claudes Entscheidung)*: keine echte Wegfindung, sondern Ausweich-Steuerung – Formationen ziehen sich an Engstellen von selbst zusammen und fächern danach wieder auf. Genau das Verhalten an Engpass und Brücke ist Teil des Tests.
- Gelände *(Claudes Entscheidung)*: flach, unsichtbare Ränder, Brücke mit Geländer – niemand fällt herunter. Höhe und Absturz kommen später.

**Nicht drin:** Gegner, Kampf, Odin, Grafik, Sound, Menüs.

**Worauf du beim Test achtest**
- Fühlt sich der Anführer direkt und smooth an?
- Welcher Modus wirkt am meisten wie eine Bande?
- Wie verhalten sie sich am Engpass, auf der Brücke, in der Kurve?

**Test-Weg:** Web-Export auf GitHub Pages (Desktop-Browser, Link), zusätzlich Windows-Download.

**Abbruch-Kriterium:** Fühlt sich nach zwei Tuning-Runden kein Modus gut an, stellen wir die Steuerung selbst in Frage.

**Technik (Claudes Entscheidung):** Godot 4 (aktuelle stabile Version), GDScript, im Repo Xander2308/RuneBlot; die Graybox liegt als eigener Prototyp-Ordner getrennt vom späteren Spiel; alle Tuning-Werte in einer Datei.

---

## Graybox 2 – Odin-Moment

**Frage:** Ist Odins Eingriff ein Highlight – fühlt sich „Zeitlupe → Kraft wählen → Beutel werfen → Entladung“ wuchtig und spannend an, und trägt die Gunst-Sanduhr?

**Szene** *(Vorschlag)*
- Eigene Szene, kein Laufen über die Map: ein offenes Graybox-Schlachtfeld (Diorama-Größe), feste Kamera schräg von oben, ganze Szene im Blick.
- Links deine Truppe (dieselben 8 Figuren und Farben wie Graybox 1), rechts 7 Gegner (graue Kapseln mit rotem Ring) + **1 Berserker** (deutlich größer, dunkelrot).
- Kampf startet nach 2 s automatisch. **N** startet die Szene neu (schnell wiederholen) – R bleibt für „Sammeln“ reserviert.
- Ende: eine Seite ist komplett gefallen → Einblendung „Sieg“ / „Niederlage“ + „N – nochmal“.

**Autokampf** *(Vorschlag, bewusst simpel)*
- Figuren laufen auf den nächsten Gegner zu und greifen an; Bogenschützen und Magier bleiben auf Abstand und schießen.
- Lebenspunkte als Balken über den Köpfen; Treffer kurz sichtbar (Aufblitzen, kleiner Rückstoß). Gefallene bleiben liegen (umgekippte Kapsel).
- Der Kampf ist so eingestellt, dass deine Truppe **ohne Odin knapp verliert** – Odin soll den Unterschied machen.
- **Berserker:** holt alle ~8 s sichtbar zu einem großen Flächenschlag aus (2,5 s Ausholen, roter Kreis am Boden wächst). Trifft er, fallen 2–3 deiner Figuren. Betäuben oder Festhalten unterbricht das Ausholen.

**Odins Gunst**
- Leiste 0–100 (oben in der Mitte). Füllt sich: **+10 pro besiegtem Gegner, +3 pro eigenem Treffer.** Startwert 50 *(Vorschlag)*.
- **Leertaste** = Odin-Modus *(Vorschlag)*. Nur möglich, wenn die Gunst mindestens für die billigste Kraft reicht – sonst Leiste/Hinweis ausgegraut.
- Im Modus: Welt auf **~2 %**, entsättigt, chromatische Aberration am Rand.
- **Sanduhr:** Solange du **wählst** (Kraft + Ziel) **und bis du wirfst**, fließt die Gunst mit **5 pro Sekunde** ab. Beim Wählen der Kraft werden ihre Kosten **reserviert** (in der Leiste markiert) – die Sanduhr kann sie nicht mehr auffressen. Läuft der Rest leer, bevor du geworfen hast → Modus endet ohne Eingriff, Reservierung verfällt zurück.
- Während der Beutel in der Schale rollt, **steht die Sanduhr** (der Wurf soll nie durch Pech beim Rollen scheitern). Beim Entladen werden die reservierten Kosten abgezogen.
- Leertaste im Wähl-Schritt = Modus abbrechen (verbrauchte Sanduhr-Gunst ist weg); im Wurf-Schritt wirft die Leertaste.

**Ablauf im Modus**
1. **Kraft wählen:** Tasten **1/2/3** oder Klick auf eine der drei Karten unten. Zu teure Kräfte sind ausgegraut.
2. **Ziel wählen:** Klick ins Schlachtfeld – Blitz: ein Gegner · Wurzeln: Kreis (Radius 3 m) · Walküren: eine eigene Figur (verwundet oder gefallen).
3. **Werfen:** Die Holzschale erscheint rechts (eigene kleine 3D-Ansicht, normale Geschwindigkeit). Klick/Leertaste wirft den Beutel; die Teile fallen mit echter Physik. Ab hier steht die Sanduhr.
4. **Ablesen:** Liegt alles still (max. ~2 s), zeigt die Schale die Kombo direkt an den Teilen (z. B. „5“ am Würfel, „×3“ an den Knochen, „Reichweite +“ an der Münze) und als Summe darunter.
5. **Entladen:** Kraftkosten werden abgezogen, die Zeitlupe löst sich, die Kraft schlägt ein.

**Kräfte** (Grundwirkung immer – der Beutel gibt nur Bonus)
- **Thors Blitz** (30 Gunst): Schaden + 2 s Betäubung an einem Gegner. Bonus = Würfelwert × Knochen-Multiplikator auf den Schaden.
- **Yggdrasils Wurzeln** (20 Gunst): alle Gegner im Kreis 3 s festgehalten. Bonus verlängert die Dauer.
- **Walküren** (40 Gunst): eine verwundete Figur voll heilen oder eine gefallene zurückholen. Bonus = Schild/extra Lebenspunkte.

**Beutel (5 Teile)**
- **Schadenswürfel W6:** Augenzahl = Grundbonus.
- **2 Knochen:** einzeln ×1; berühren sich ×2; liegen übereinander ×3.
- **Münze:** Kopf = Reichweite/Radius +50 % (Blitz springt dann auf einen zweiten Gegner über); Zahl = nichts.
- **Runentafel** (4 Seiten): Thurisaz = +1 s Betäubung/Festhalten · Sowilo = +50 % Bonus · Algiz = Truppe kurz geschützt · Isa = nichts.

**Nur dieses Limit-Modell** (Sanduhr), keine umschaltbaren Alternativen *(Claudes Entscheidung – du hast C gewählt)*.

**Nicht drin:** Truppensteuerung/Laufen, Beute, Beutel zusammenstellen, Skilltree, Höhle, Grafik, Sound.

**Worauf du beim Test achtest**
- Ist der Moment ein Highlight? Fühlt sich der Wechsel in die Zeitlupe gut an?
- Erzeugt die Sanduhr gute Spannung – oder Hektik?
- Liest du die Kombo in der Schale sofort?
- Macht Odin den Unterschied zwischen Niederlage und Sieg?

**Test-Weg:** wie Graybox 1 (GitHub-Pages-Link, Windows-Download). Graybox 1 bleibt erreichbar (Umschalten im Startbildschirm oder per Taste) *(Vorschlag)*.

**Abbruch-Kriterium:** Wenn sich der Eingriff nach zwei Tuning-Runden nicht wie ein Highlight anfühlt, stellen wir Ablauf oder Beutel grundsätzlich in Frage.
