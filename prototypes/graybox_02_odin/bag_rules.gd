class_name BagRules
extends RefCounted
## Turns what lies in the bowl into a combo. Readings:
## {die: 1..6, bones: 0 apart / 1 touching / 2 stacked, coin: heads?, rune: THURISAZ..ISA}

enum { THURISAZ, SOWILO, ALGIZ, ISA }
const RUNE_NAMES := ["Thurisaz", "Sowilo", "Algiz", "Isa"]

static func combo(r: Dictionary) -> Dictionary:
	var mult: int = [1, 2, 3][clampi(int(r.bones), 0, 2)]
	var bonus := float(r.die) * mult
	var labels: Array[String] = [str(r.die)]
	if mult > 1:
		labels.append("×%d" % mult)
	if int(r.rune) == SOWILO:
		bonus *= 1.5
		labels.append("Sowilo: +50 %")
	var range_mul := 1.5 if r.coin else 1.0
	if r.coin:
		labels.append("Reichweite +")
	var extra := 1.0 if int(r.rune) == THURISAZ else 0.0
	if extra > 0.0:
		labels.append("Thurisaz: +1 s")
	var shield := int(r.rune) == ALGIZ
	if shield:
		labels.append("Algiz: Schutz")
	return {"bonus": bonus, "multiplier": mult, "range_mul": range_mul, "extra_seconds": extra, "shield": shield, "labels": labels}
