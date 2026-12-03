class_name EnemySpawner
extends Node
## Genera enemigos en un punto aleatorio del borde de la pantalla (un poco
## por fuera) a intervalos regulares. Entrega cada enemigo por señal.

signal enemy_spawned(enemy: Enemy)

@export var enemy_scene: PackedScene
@export var target: Node2D
@export var spawn_interval: float = 1.5
@export var spawn_margin: float = 32.0 ## Distancia fuera de pantalla.

## Escalado de dificultad; lo ajusta GestorDeOleadas al iniciar cada oleada.
var multiplicador_vida: float = 1.0
var multiplicador_velocidad: float = 1.0
var enemigos_por_spawn: int = 1

@onready var _spawn_timer: Timer = $SpawnTimer


func _ready() -> void:
	_spawn_timer.wait_time = spawn_interval
	_spawn_timer.timeout.connect(spawn_enemy)


func start() -> void:
	_spawn_timer.start()


func stop() -> void:
	_spawn_timer.stop()


func set_intervalo(segundos: float) -> void:
	spawn_interval = segundos
	_spawn_timer.wait_time = segundos


func spawn_enemy() -> void:
	for i: int in enemigos_por_spawn:
		var enemy := enemy_scene.instantiate() as Enemy
		enemy.setup(_get_random_edge_position(), target, multiplicador_vida, multiplicador_velocidad)
		enemy_spawned.emit(enemy)


func _get_random_edge_position() -> Vector2:
	var rect: Rect2 = get_viewport().get_visible_rect().grow(spawn_margin)
	var pos: Vector2
	match randi() % 4:
		0: # Arriba
			pos = Vector2(randf_range(rect.position.x, rect.end.x), rect.position.y)
		1: # Abajo
			pos = Vector2(randf_range(rect.position.x, rect.end.x), rect.end.y)
		2: # Izquierda
			pos = Vector2(rect.position.x, randf_range(rect.position.y, rect.end.y))
		_: # Derecha
			pos = Vector2(rect.end.x, randf_range(rect.position.y, rect.end.y))
	return pos
