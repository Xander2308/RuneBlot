class_name Gunst
extends RefCounted
## Odin's favour, 0..100. A chosen power reserves its cost; the hourglass only drains the free part.

const MAX := 100.0

var value := 0.0
var reserved := 0.0

func add(amount: float) -> void:
	value = clampf(value + amount, 0.0, MAX)

func can_enter(min_cost: float) -> bool:
	return value >= min_cost

func free_part() -> float:
	return maxf(0.0, value - reserved)

func reserve(cost: float) -> bool:
	if value < cost:
		return false
	reserved = cost
	return true

func unreserve() -> void:
	reserved = 0.0

## Drains only the unreserved part. Returns false once that part is empty.
func drain(amount: float) -> bool:
	var take := minf(amount, free_part())
	value -= take
	return free_part() > 0.0001

func spend_reserved() -> void:
	value = maxf(0.0, value - reserved)
	reserved = 0.0
