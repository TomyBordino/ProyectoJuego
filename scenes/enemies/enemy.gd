class_name Enemy
extends Area2D
## Enemigo básico: avanza en línea recta hacia su objetivo. Si toca el
## Núcleo le hace daño por contacto y se destruye.

signal died(enemy: Enemy, killed_by_player: bool)

@export var speed: float = 80.0
@export var contact_damage: int = 10
@export var radius: float = 14.0
@export var color: Color = Color(0.9, 0.2, 0.2)
## Esencia que recibe el jugador al destruirlo.
@export var recompensa_esencia: int = 3

var _target: Node2D = null
var _start_position: Vector2 = Vector2.ZERO
var _dying: bool = false
var _multiplicador_vida: float = 1.0
var _multiplicador_velocidad: float = 1.0

@onready var _health: HealthComponent = $HealthComponent


func setup(start_position: Vector2, target: Node2D,
		multiplicador_vida: float = 1.0, multiplicador_velocidad: float = 1.0) -> void:
	_start_position = start_position
	_target = target
	_multiplicador_vida = multiplicador_vida
	_multiplicador_velocidad = multiplicador_velocidad


func _ready() -> void:
	global_position = _start_position
	add_to_group(&"enemies")
	speed *= _multiplicador_velocidad
	_health.set_max_health(roundi(_health.max_health * _multiplicador_vida))
	_health.died.connect(_on_health_died)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_target):
		return
	global_position = global_position.move_toward(_target.global_position, speed * delta)


func take_damage(amount: int) -> void:
	if not _dying:
		_health.take_damage(amount)


func is_dying() -> bool:
	return _dying


func _on_body_entered(body: Node2D) -> void:
	var core := body as Core
	if core == null or _dying:
		return
	core.take_damage(contact_damage)
	_die(false)


func _on_health_died() -> void:
	_die(true)


func _die(killed_by_player: bool) -> void:
	_dying = true
	died.emit(self, killed_by_player)
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color)
