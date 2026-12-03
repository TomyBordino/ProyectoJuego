class_name HealthComponent
extends Node
## Componente de vida reutilizable. Se agrega como hijo de cualquier entidad
## (Núcleo, enemigos, jefes...) y comunica los cambios mediante señales.

signal health_changed(current: int, maximum: int)
signal died

@export var max_health: int = 100

var current_health: int


func _ready() -> void:
	current_health = max_health


func take_damage(amount: int) -> void:
	if is_dead() or amount <= 0:
		return
	current_health = maxi(current_health - amount, 0)
	health_changed.emit(current_health, max_health)
	if current_health == 0:
		died.emit()


func heal(amount: int) -> void:
	if is_dead() or amount <= 0:
		return
	current_health = mini(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)


## Cambia la vida máxima (p. ej. escalado por oleada). Por defecto rellena.
func set_max_health(value: int, refill: bool = true) -> void:
	max_health = maxi(value, 1)
	current_health = max_health if refill else mini(current_health, max_health)
	health_changed.emit(current_health, max_health)


func is_dead() -> bool:
	return current_health <= 0
