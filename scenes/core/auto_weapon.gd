class_name AutoWeapon
extends Node2D
## Arma automática: cada `1 / fire_rate` segundos dispara al enemigo más
## cercano dentro de `attack_range`. No sabe dónde viven los proyectiles:
## los entrega mediante la señal `projectile_spawned`.

signal projectile_spawned(projectile: Projectile)

@export var projectile_scene: PackedScene
@export_range(0.1, 20.0) var fire_rate: float = 2.0 ## Disparos por segundo.
@export var attack_range: float = 300.0
@export var damage: int = 10
@export var projectile_speed: float = 500.0

@onready var _detection_area: Area2D = $DetectionArea
@onready var _detection_shape: CollisionShape2D = $DetectionArea/CollisionShape2D
@onready var _fire_timer: Timer = $FireTimer


func _ready() -> void:
	# Shape propia para que cambiar el rango no afecte a otras instancias.
	var shape := CircleShape2D.new()
	shape.radius = attack_range
	_detection_shape.shape = shape

	_fire_timer.wait_time = 1.0 / fire_rate
	_fire_timer.timeout.connect(_on_fire_timer_timeout)
	_fire_timer.start()


func set_active(active: bool) -> void:
	if active:
		_fire_timer.start()
	else:
		_fire_timer.stop()


func get_nearest_target() -> Enemy:
	var nearest: Enemy = null
	var nearest_dist_sq: float = INF
	for area: Area2D in _detection_area.get_overlapping_areas():
		var enemy := area as Enemy
		if enemy == null or enemy.is_dying():
			continue
		var dist_sq: float = global_position.distance_squared_to(enemy.global_position)
		if dist_sq < nearest_dist_sq:
			nearest_dist_sq = dist_sq
			nearest = enemy
	return nearest


func _on_fire_timer_timeout() -> void:
	var target: Enemy = get_nearest_target()
	if target != null:
		_shoot_at(target)


func _shoot_at(target: Enemy) -> void:
	var projectile := projectile_scene.instantiate() as Projectile
	var direction: Vector2 = global_position.direction_to(target.global_position)
	projectile.setup(global_position, direction, projectile_speed, damage)
	projectile_spawned.emit(projectile)
