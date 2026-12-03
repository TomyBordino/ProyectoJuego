class_name OndaPulso
extends Node2D
## Onda circular que se expande desde el Núcleo hasta `stats.alcance`.
## Golpea una vez a cada enemigo que alcanza y lo empuja hacia afuera.
## Con varias "copias" (Prisma de División) salen ondas escalonadas.

@export var duracion_expansion: float = 0.35
@export var retraso_entre_ondas: float = 0.15
@export var grosor: float = 5.0

var _contexto: ContextoHechizo
var _radio_maximo: float = 170.0
var _radio_actual: float = 0.0
var _tiempo: float = 0.0
var _golpeados: Dictionary = {}


func preparar(contexto: ContextoHechizo) -> void:
	_contexto = contexto


func _ready() -> void:
	global_position = _contexto.origen
	_radio_maximo = _contexto.stats.alcance
	_tiempo = -retraso_entre_ondas * _contexto.indice


func _physics_process(delta: float) -> void:
	_tiempo += delta
	if _tiempo < 0.0:
		return
	var t: float = clampf(_tiempo / duracion_expansion, 0.0, 1.0)
	_radio_actual = _radio_maximo * ease(t, 0.4) # Arranca rápido, frena al final.
	_golpear_alcanzados()
	queue_redraw()
	if t >= 1.0:
		queue_free()


func _golpear_alcanzados() -> void:
	for nodo: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemigo := nodo as Enemy
		if enemigo == null or enemigo.is_dying() or _golpeados.has(enemigo.get_instance_id()):
			continue
		var distancia: float = global_position.distance_to(enemigo.global_position)
		if distancia <= _radio_actual + enemigo.data.radio:
			_golpeados[enemigo.get_instance_id()] = true
			var hacia_afuera: Vector2 = global_position.direction_to(enemigo.global_position)
			enemigo.recibir_danio(_contexto.stats.crear_danio(enemigo, hacia_afuera))
			_contexto.intentar_eco()


func _draw() -> void:
	if _tiempo < 0.0:
		return
	var t: float = clampf(_tiempo / duracion_expansion, 0.0, 1.0)
	var base: Color = _contexto.stats.color
	var intensidad: float = 2.0 * (1.0 - t) + 0.4
	var color := Color(base.r * intensidad, base.g * intensidad, base.b * intensidad, 1.0 - t)
	draw_circle(Vector2.ZERO, _radio_actual, Color(base, 0.08 * (1.0 - t)))
	draw_arc(Vector2.ZERO, _radio_actual, 0.0, TAU, 48, color, grosor * (1.0 - t) + 1.0)
