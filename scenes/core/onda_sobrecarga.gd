class_name OndaSobrecarga
extends Node2D
## Onda expansiva en forma de cono del Pulso de Sobrecarga. Se expande
## hasta `alcance` y golpea una vez a cada enemigo dentro del cono,
## empujándolo lejos del Núcleo. Se crea por código.

const COLOR_ONDA: Color = Color(0.55, 0.9, 1.0)

var _direccion: Vector2 = Vector2.UP
var _alcance: float = 260.0
var _mitad_angulo: float = deg_to_rad(50.0)
var _empuje: float = 450.0
var _danio: int = 0
var _duracion: float = 0.28
var _tiempo: float = 0.0
var _radio_actual: float = 0.0
var _golpeados: Dictionary = {}


func configurar(origen: Vector2, direccion: Vector2, alcance: float, angulo_grados: float,
		empuje: float, danio: int) -> void:
	global_position = origen
	_direccion = direccion.normalized()
	_alcance = alcance
	_mitad_angulo = deg_to_rad(angulo_grados * 0.5)
	_empuje = empuje
	_danio = maxi(danio, 0)


func _physics_process(delta: float) -> void:
	_tiempo += delta
	var t: float = clampf(_tiempo / _duracion, 0.0, 1.0)
	_radio_actual = _alcance * ease(t, 0.35)
	_golpear_alcanzados()
	queue_redraw()
	if _tiempo >= _duracion + 0.15: # Un instante extra para desvanecerse.
		queue_free()


func _golpear_alcanzados() -> void:
	for nodo: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemigo := nodo as Enemy
		if enemigo == null or enemigo.is_dying() or _golpeados.has(enemigo.get_instance_id()):
			continue
		var hacia: Vector2 = enemigo.global_position - global_position
		if hacia.length() > _radio_actual + enemigo.data.radio:
			continue
		if absf(_direccion.angle_to(hacia)) > _mitad_angulo:
			continue
		_golpeados[enemigo.get_instance_id()] = true
		var direccion: Vector2 = hacia.normalized()
		if direccion == Vector2.ZERO:
			direccion = _direccion
		# El empuje va aparte: así funciona también con daño 0.
		enemigo.aplicar_empuje(direccion * _empuje)
		if _danio > 0:
			enemigo.recibir_danio(Danio.crear(_danio, RunaData.Elemento.ARCANO, direccion))


func _draw() -> void:
	var t: float = clampf(_tiempo / (_duracion + 0.15), 0.0, 1.0)
	var alfa: float = 1.0 - t
	var angulo: float = _direccion.angle()
	var intensidad: float = 2.6 * alfa + 0.4 # HDR para el Glow.
	var borde := Color(COLOR_ONDA.r * intensidad, COLOR_ONDA.g * intensidad,
			COLOR_ONDA.b * intensidad, alfa)
	# Abanico relleno tenue.
	var puntos: PackedVector2Array = [Vector2.ZERO]
	for i: int in 17:
		var a: float = angulo - _mitad_angulo + (_mitad_angulo * 2.0) * i / 16.0
		puntos.append(Vector2.from_angle(a) * _radio_actual)
	if _radio_actual > 1.0:
		draw_colored_polygon(puntos, Color(COLOR_ONDA, 0.12 * alfa))
	draw_arc(Vector2.ZERO, _radio_actual, angulo - _mitad_angulo, angulo + _mitad_angulo,
			24, borde, 6.0 * alfa + 1.0)
