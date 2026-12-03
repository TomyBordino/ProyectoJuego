class_name RayoEncadenado
extends Node2D
## Hechizo instantáneo: golpea al objetivo y salta `stats.rebotes` veces al
## enemigo no golpeado más cercano (dentro de `radio_salto`). Se dibuja como
## un rayo quebrado que se desvanece.
##
## Con varios "proyectiles" (Prisma de División), el rayo N empieza en el
## N-ésimo enemigo más cercano al Núcleo, así cada rayo abre su propia cadena.

@export var radio_salto: float = 170.0
@export var duracion_visual: float = 0.2
@export var grosor: float = 3.0
@export var segmentos_por_tramo: int = 5
@export var desvio_maximo: float = 10.0

var _contexto: ContextoHechizo
var _puntos: PackedVector2Array = []
var _tiempo: float = 0.0
var _origen_orden: Vector2 = Vector2.ZERO


func preparar(contexto: ContextoHechizo) -> void:
	_contexto = contexto


func _ready() -> void:
	top_level = true # Dibuja en coordenadas globales.
	global_position = Vector2.ZERO
	_resolver_cadena()


func _process(delta: float) -> void:
	_tiempo += delta
	if _tiempo >= duracion_visual:
		queue_free()
		return
	queue_redraw()


func _resolver_cadena() -> void:
	var stats: EstadisticasHechizo = _contexto.stats
	var golpeados: Dictionary = {}
	var desde: Vector2 = _contexto.origen
	var actual: Enemy = _elegir_primer_objetivo()
	var saltos_restantes: int = stats.rebotes
	# Arco Voltaico Nv.3: alcanza al doble de enemigos (saltos + 1, x2).
	if stats.tiene_evolucion(RunaData.Evolucion.CADENA_DOBLE):
		saltos_restantes = (stats.rebotes + 1) * 2 - 1
	_puntos.append(desde)

	while actual != null:
		golpeados[actual.get_instance_id()] = true
		var punto: Vector2 = actual.global_position
		actual.recibir_danio(stats.crear_danio(actual, desde.direction_to(punto)))
		_contexto.intentar_eco()
		_puntos.append(punto)

		if saltos_restantes <= 0:
			break
		saltos_restantes -= 1
		desde = punto
		actual = _buscar_cercano(desde, radio_salto, golpeados)


func _elegir_primer_objetivo() -> Enemy:
	if _contexto.indice == 0:
		var objetivo := _contexto.objetivo as Enemy
		if is_instance_valid(objetivo) and not objetivo.is_dying():
			return objetivo
	# Rayos extra: el N-ésimo enemigo más cercano dentro del alcance.
	var candidatos: Array[Enemy] = []
	for nodo: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemigo := nodo as Enemy
		if enemigo != null and not enemigo.is_dying() \
				and _contexto.origen.distance_to(enemigo.global_position) <= _contexto.stats.alcance:
			candidatos.append(enemigo)
	if candidatos.is_empty():
		return null
	_origen_orden = _contexto.origen
	candidatos.sort_custom(_mas_cerca_del_origen)
	return candidatos[mini(_contexto.indice, candidatos.size() - 1)]


func _mas_cerca_del_origen(a: Enemy, b: Enemy) -> bool:
	return _origen_orden.distance_squared_to(a.global_position) \
			< _origen_orden.distance_squared_to(b.global_position)


func _buscar_cercano(desde: Vector2, radio: float, excluir: Dictionary) -> Enemy:
	var mejor: Enemy = null
	var mejor_dist_sq: float = radio * radio
	for nodo: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemigo := nodo as Enemy
		if enemigo == null or enemigo.is_dying() or excluir.has(enemigo.get_instance_id()):
			continue
		var dist_sq: float = desde.distance_squared_to(enemigo.global_position)
		if dist_sq < mejor_dist_sq:
			mejor_dist_sq = dist_sq
			mejor = enemigo
	return mejor


func _draw() -> void:
	if _puntos.size() < 2:
		return
	var t: float = clampf(_tiempo / duracion_visual, 0.0, 1.0)
	var base: Color = _contexto.stats.color
	var intensidad: float = 2.5 * (1.0 - t) + 0.5
	var color := Color(base.r * intensidad, base.g * intensidad, base.b * intensidad, 1.0 - t)
	# Se recalcula cada frame: el rayo "tiembla" mientras se desvanece.
	for i: int in _puntos.size() - 1:
		draw_polyline(_quebrar(_puntos[i], _puntos[i + 1]), color, grosor * (1.0 - t) + 1.0)


func _quebrar(a: Vector2, b: Vector2) -> PackedVector2Array:
	var resultado: PackedVector2Array = [a]
	var normal: Vector2 = (b - a).orthogonal().normalized()
	for s: int in range(1, segmentos_por_tramo):
		var p: float = float(s) / segmentos_por_tramo
		resultado.append(a.lerp(b, p) + normal * randf_range(-desvio_maximo, desvio_maximo))
	resultado.append(b)
	return resultado
