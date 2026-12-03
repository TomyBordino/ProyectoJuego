class_name Core
extends StaticBody2D
## El Núcleo Mágico: estático en el centro. Delega la vida en HealthComponent
## y el ataque en AutoWeapon; solo re-emite señales hacia afuera.

signal health_changed(current: int, maximum: int)
signal destroyed

@export var radius: float = 32.0
@export var color: Color = Color(0.3, 0.8, 1.0)

@onready var health: HealthComponent = $HealthComponent
@onready var weapon: AutoWeapon = $AutoWeapon


func _ready() -> void:
	health.health_changed.connect(_on_health_changed)
	health.died.connect(_on_died)


func take_damage(amount: int) -> void:
	health.take_damage(amount)


func _on_health_changed(current: int, maximum: int) -> void:
	health_changed.emit(current, maximum)
	queue_redraw()


func _on_died() -> void:
	weapon.set_active(false)
	destroyed.emit()


func _draw() -> void:
	# Placeholder visual: el núcleo se oscurece a medida que pierde vida.
	var hp_ratio: float = float(health.current_health) / float(health.max_health)
	draw_circle(Vector2.ZERO, radius, color.darkened(0.6 * (1.0 - hp_ratio)))
	# Radio de ataque (guía visual).
	draw_arc(Vector2.ZERO, weapon.attack_range, 0.0, TAU, 64, Color(color, 0.2), 1.0)
