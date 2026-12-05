extends Node3D
## Skała – złoże kamienia. Maleje przy wydobyciu, znika po wyczerpaniu.

const FULL := 15

var amount := FULL
var radius := 0.75


func mined() -> void:
	amount -= 1
	scale = Vector3.ONE * (0.45 + 0.55 * float(amount) / float(FULL))
	radius = 0.75 * scale.x
