class_name Projectile
extends Area2D
## Proyectil lineal. Se configura con setup() ANTES de entrar al árbol y
## aplica su posición en _ready(), así quien lo instancia no necesita
## conocer el contenedor donde se agrega.

@export var radius: float = 5.0
@export var lifetime: float = 2.0
@export var color: Color = Color(1.0, 0.9, 0.3)

var _start_position: Vector2 = Vector2.ZERO
var _direction: Vector2 = Vector2.RIGHT
var _speed: float = 500.0
var _damage: int = 10
var _has_hit: bool = false


func setup(start_position: Vector2, direction: Vector2, speed: float, damage: int,
		tint: Color = Color(1.0, 0.9, 0.3)) -> void:
	_start_position = start_position
	color = tint
	_direction = direction.normalized()
	_speed = speed
	_damage = damage


func _ready() -> void:
	global_position = _start_position
	rotation = _direction.angle()
	area_entered.connect(_on_area_entered)
	# Autodestrucción si no impacta (respeta la pausa).
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	global_position += _direction * _speed * delta


func _on_area_entered(area: Area2D) -> void:
	if _has_hit:
		return
	var enemy := area as Enemy
	if enemy == null or enemy.is_dying():
		return
	_has_hit = true
	enemy.take_damage(_damage)
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color)
