class_name GestorDeOleadas
extends Node
## Ciclo de NIVELES con cuota fija de enemigos (sin límite de tiempo):
##   iniciar_siguiente_nivel() → combate por lotes → cuando se eliminan
##   todos los enemigos de la cuota → limpia, apaga runas y emite
##   `nivel_completado` (Main da la recompensa y abre la tienda).
##
## Cuota:   total = cuota_base + nivel × cuota_por_nivel   (6 + nivel×2)
##          + 1 Jefe/Coloso al FINAL en los niveles múltiplos de 5.
## Vida:    base × (1 + (nivel-1) × 0.18)     (lineal, sin explosión)
## Ritmo:   nivel 1 → lotes de 2 cada 2.5 s; escala suave hasta lotes de
##          3–4 cada 1.8 s en `nivel_ritmo_maximo`.
## Mezcla:  el arquetipo base (Enjambre) rellena la cuota; cada arquetipo
##          extra ocupa `proporcion_en_nivel` (20%) desde su `oleada_minima`
##          (Escudado nivel 3, Tirador nivel 4). La composición se arma al
##          empezar el nivel como un mazo barajado: la cuota es exacta.
##
## Cuentan para la cuota SOLO los enemigos del mazo (y el jefe): los
## proyectiles de Tiradores y las invocaciones no suman ni bloquean el fin.
## Un enemigo de la cuota que choca contra el Núcleo también cuenta como
## "eliminado" (ya no está en la arena); si no, el nivel nunca terminaría.

signal nivel_iniciado(nivel: int, total_enemigos: int)
signal progreso_nivel(eliminados: int, total: int)
signal nivel_completado(nivel: int)

@export var spawner: EnemySpawner
@export var gestor_runas: GestorDeRunas
@export var contenedor_enemigos: Node
@export var contenedor_proyectiles: Node

@export_group("Arquetipos")
## Rellena todo lo que no ocupan los extras (Enjambre).
@export var arquetipo_base: EnemigoData
## Extras con `proporcion_en_nivel` > 0 y `oleada_minima` = nivel de entrada.
@export var arquetipos: Array[EnemigoData] = []

@export_group("Cuota")
@export var cuota_base: int = 6
@export var cuota_por_nivel: int = 2

@export_group("Dificultad")
## vida = base × (1 + (nivel-1) × crecimiento_vida_lineal)
@export var crecimiento_vida_lineal: float = 0.18
## Velocidad: +2% por nivel, con tope para que siga siendo legible.
@export var aumento_velocidad_por_nivel: float = 0.02
@export var multiplicador_velocidad_maximo: float = 1.35

@export_group("Ritmo de aparición")
@export var lote_inicial: int = 2
@export var intervalo_inicial: float = 2.5
@export var lote_maximo_min: int = 3
@export var lote_maximo_max: int = 4
@export var intervalo_minimo: float = 1.8
## Nivel en el que el ritmo llega a su máximo (interpolación lineal).
@export var nivel_ritmo_maximo: int = 15
## Respiro antes del primer lote.
@export var retraso_primer_lote: float = 0.8

@export_group("Jefes")
@export var escena_jefe: PackedScene
## null = el EnemigoData que ya trae la escena del jefe.
@export var data_jefe: EnemigoData
## Si no hay escena de jefe, sale este arquetipo (Coloso) como cierre.
@export var data_coloso: EnemigoData
## 5 = niveles 5, 10, 15... 0 = nunca.
@export var cada_n_niveles_jefe: int = 5

@export_group("Recompensas")
@export var esencia_por_nivel_base: int = 15
@export var esencia_por_nivel_extra: int = 5
## XP "cruda" (Main le aplica el multiplicador del meta + Cosecha).
@export var xp_por_nivel_base: float = 10.0
@export var xp_por_nivel_extra: float = 6.0

var nivel_actual: int = 0
var total_enemigos_nivel: int = 0
var enemigos_spawneados: int = 0
var enemigos_eliminados: int = 0

var _en_curso: bool = false
var _es_nivel_jefe: bool = false
## Composición pendiente del nivel (null = el jefe/coloso de cierre).
var _mazo: Array = []
var _lote_min: int = 2
var _lote_max: int = 2
var _intervalo: float = 2.5
var _timer_lote: Timer


func _ready() -> void:
	_timer_lote = Timer.new()
	_timer_lote.one_shot = false
	_timer_lote.timeout.connect(_spawnear_lote)
	add_child(_timer_lote)


# --- API pública -----------------------------------------------------------

func iniciar_siguiente_nivel() -> void:
	nivel_actual += 1
	var indice: int = nivel_actual - 1
	_es_nivel_jefe = es_nivel_de_jefe(nivel_actual)

	total_enemigos_nivel = cuota_base + nivel_actual * cuota_por_nivel
	if _es_nivel_jefe:
		total_enemigos_nivel += 1
	enemigos_spawneados = 0
	enemigos_eliminados = 0

	spawner.stop() # El gestor marca el ritmo; el timer propio del spawner no se usa.
	spawner.multiplicador_vida = 1.0 + indice * crecimiento_vida_lineal
	spawner.multiplicador_velocidad = minf(1.0 + indice * aumento_velocidad_por_nivel,
			multiplicador_velocidad_maximo)
	_armar_mazo()
	_configurar_ritmo()

	_en_curso = true
	gestor_runas.set_activo(true)
	nivel_iniciado.emit(nivel_actual, total_enemigos_nivel)
	progreso_nivel.emit(enemigos_eliminados, total_enemigos_nivel)
	_timer_lote.start(retraso_primer_lote)


## Corta el nivel sin recompensa (p. ej. Game Over).
func detener() -> void:
	_en_curso = false
	_timer_lote.stop()
	spawner.stop()


func esta_en_curso() -> bool:
	return _en_curso


func es_nivel_de_jefe(nivel: int) -> bool:
	if cada_n_niveles_jefe <= 0 or nivel % cada_n_niveles_jefe != 0:
		return false
	return escena_jefe != null or data_coloso != null


func fue_nivel_de_jefe() -> bool:
	return _es_nivel_jefe


func get_recompensa_esencia() -> int:
	return esencia_por_nivel_base + esencia_por_nivel_extra * (nivel_actual - 1)


func get_recompensa_xp() -> float:
	return xp_por_nivel_base + xp_por_nivel_extra * (nivel_actual - 1)


## Progreso 0..1 del nivel (para barras).
func get_progreso() -> float:
	return float(enemigos_eliminados) / maxf(float(total_enemigos_nivel), 1.0)


# --- Interno ---------------------------------------------------------------

## Mazo barajado: extras redondeados a su proporción, el resto es el arquetipo
## base. El cierre de jefe (null) va SIEMPRE al final.
func _armar_mazo() -> void:
	_mazo.clear()
	var normales: int = total_enemigos_nivel - (1 if _es_nivel_jefe else 0)
	for data: EnemigoData in arquetipos:
		if data == null or data == arquetipo_base or nivel_actual < data.oleada_minima:
			continue
		var cantidad: int = roundi(normales * data.proporcion_en_nivel)
		for i: int in mini(cantidad, normales - _mazo.size()):
			_mazo.append(data)
	while _mazo.size() < normales:
		_mazo.append(arquetipo_base)
	_mazo.shuffle()
	if _es_nivel_jefe:
		_mazo.append(null)


func _configurar_ritmo() -> void:
	var t: float = clampf(float(nivel_actual - 1) / maxf(float(nivel_ritmo_maximo - 1), 1.0), 0.0, 1.0)
	_lote_min = roundi(lerpf(lote_inicial, lote_maximo_min, t))
	_lote_max = roundi(lerpf(lote_inicial, lote_maximo_max, t))
	_intervalo = lerpf(intervalo_inicial, intervalo_minimo, t)


func _spawnear_lote() -> void:
	if not _en_curso:
		return
	# start(retraso) pisa wait_time: tras el primer lote vuelve al intervalo del nivel.
	if not is_equal_approx(_timer_lote.wait_time, _intervalo):
		_timer_lote.wait_time = _intervalo
		_timer_lote.start()
	var lote: Array[EnemigoData] = []
	var cantidad: int = randi_range(_lote_min, _lote_max)
	while lote.size() < cantidad and not _mazo.is_empty() and _mazo.front() != null:
		lote.append(_mazo.pop_front())
	if not lote.is_empty():
		for enemy: Enemy in spawner.spawn_lote(lote):
			_registrar_de_cuota(enemy)
	elif not _mazo.is_empty(): # Solo queda el cierre: el Jefe/Coloso sale solo.
		_mazo.pop_front()
		_registrar_de_cuota(_crear_cierre())
	if _mazo.is_empty():
		_timer_lote.stop()


func _crear_cierre() -> Enemy:
	if escena_jefe != null:
		return spawner.spawn_jefe(escena_jefe, data_jefe)
	return spawner.spawn_jefe(null, data_coloso)


func _registrar_de_cuota(enemy: Enemy) -> void:
	if enemy == null:
		return
	enemigos_spawneados += 1
	enemy.died.connect(_on_enemigo_de_cuota_murio)


func _on_enemigo_de_cuota_murio(_enemy: Enemy, _por_jugador: bool) -> void:
	if not _en_curso:
		return
	enemigos_eliminados += 1
	progreso_nivel.emit(enemigos_eliminados, total_enemigos_nivel)
	if enemigos_eliminados >= total_enemigos_nivel:
		_completar_nivel()


func _completar_nivel() -> void:
	if not _en_curso:
		return
	_en_curso = false
	_timer_lote.stop()
	spawner.stop()
	gestor_runas.set_activo(false)
	_limpiar(contenedor_enemigos)
	_limpiar(contenedor_proyectiles)
	nivel_completado.emit(nivel_actual)


func _limpiar(contenedor: Node) -> void:
	for hijo: Node in contenedor.get_children():
		hijo.queue_free()
