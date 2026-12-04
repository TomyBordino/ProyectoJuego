class_name EnemySpawner
extends Node
## Genera enemigos en el borde de la pantalla (un poco por fuera).
##
## Con el sistema de niveles, GestorDeOleadas marca el ritmo y llama a
## spawn_lote(); el timer propio (spawn_tick) queda para modos libres.
## En cada tick elige un arquetipo por sorteo ponderado (tabla que define
## GestorDeOleadas) y genera un grupo de `data.tamanio_grupo` enemigos.
## También crea las invocaciones que piden los enemigos (proyectiles de
## Tiradores, minions de Invocadores), así todo enemigo pasa por la misma
## señal `enemy_spawned`.

signal enemy_spawned(enemy: Enemy)

@export var enemy_scene: PackedScene
@export var target: Node2D
@export var spawn_interval: float = 1.5
@export var spawn_margin: float = 32.0 ## Distancia fuera de pantalla.

## Escalado de dificultad; lo ajusta GestorDeOleadas al iniciar cada nivel.
var multiplicador_vida: float = 1.0
var multiplicador_velocidad: float = 1.0
var grupos_por_spawn: int = 1

var _arquetipos: Array[EnemigoData] = []
var _pesos: Array[float] = []
var _peso_total: float = 0.0

@onready var _spawn_timer: Timer = $SpawnTimer


func _ready() -> void:
	_spawn_timer.wait_time = spawn_interval
	_spawn_timer.timeout.connect(spawn_tick)


func start() -> void:
	_spawn_timer.start()


func stop() -> void:
	_spawn_timer.stop()


func set_intervalo(segundos: float) -> void:
	spawn_interval = segundos
	_spawn_timer.wait_time = segundos


## Tabla de aparición de la oleada: arquetipos con su peso relativo.
func set_tabla_aparicion(arquetipos: Array[EnemigoData], pesos: Array[float]) -> void:
	assert(arquetipos.size() == pesos.size())
	_arquetipos = arquetipos
	_pesos = pesos
	_peso_total = 0.0
	for peso: float in _pesos:
		_peso_total += peso


func spawn_tick() -> void:
	for i: int in grupos_por_spawn:
		var data: EnemigoData = _elegir_arquetipo()
		if data != null:
			spawn_grupo(data)


func spawn_grupo(data: EnemigoData) -> void:
	var centro: Vector2 = _get_random_edge_position()
	for i: int in maxi(data.tamanio_grupo, 1):
		var desvio := Vector2.ZERO
		if data.tamanio_grupo > 1:
			desvio = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * data.dispersion_grupo
		crear_enemigo(data, centro + desvio)


## `escena` permite usar otra escena (Jefes); null = enemy_scene genérica.
## `data` null = el EnemigoData que ya trae la escena.
func crear_enemigo(data: EnemigoData, posicion: Vector2, direccion: Vector2 = Vector2.ZERO,
		escena: PackedScene = null) -> Enemy:
	var enemy := (escena if escena != null else enemy_scene).instantiate() as Enemy
	enemy.setup(data, posicion, target, multiplicador_vida, multiplicador_velocidad, direccion)
	enemy.invocacion_solicitada.connect(crear_enemigo)
	enemy_spawned.emit(enemy)
	return enemy


## Lote de un nivel: todos salen juntos de un mismo punto del borde
## (dispersos), uno por EnemigoData. Devuelve los creados para que
## GestorDeOleadas los cuente en la cuota.
func spawn_lote(datas: Array[EnemigoData]) -> Array[Enemy]:
	var creados: Array[Enemy] = []
	var centro: Vector2 = _get_random_edge_position()
	for data: EnemigoData in datas:
		var desvio := Vector2.ZERO
		if datas.size() > 1:
			desvio = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * data.dispersion_grupo
		creados.append(crear_enemigo(data, centro + desvio))
	return creados


## Aparece desde un borde de la pantalla, como cualquier enemigo.
func spawn_jefe(escena: PackedScene, data: EnemigoData = null) -> Enemy:
	return crear_enemigo(data, _get_random_edge_position(), Vector2.ZERO, escena)


func _elegir_arquetipo() -> EnemigoData:
	if _peso_total <= 0.0:
		return null
	var tirada: float = randf() * _peso_total
	for i: int in _arquetipos.size():
		tirada -= _pesos[i]
		if tirada <= 0.0:
			return _arquetipos[i]
	return _arquetipos.back()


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
