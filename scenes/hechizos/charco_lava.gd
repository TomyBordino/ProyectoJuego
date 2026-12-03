class_name CharcoLava
extends Node2D
## Evolución de Chispa Ígnea (Nv. 3): charco que queda en el suelo tras un
## impacto. Cada `intervalo` golpea a los enemigos encima con daño de Fuego
## (que a su vez suma cargas de Quemadura). Se crea por código.

@export var radio: float = 42.0
@export var duracion: float = 2.5
@export var intervalo: float = 0.4
## Fracción del daño del hechizo que hace cada tick.
@export var fraccion_danio: float = 0.35

var _danio_tick: int = 1
var _fuente: RunaInstancia = null
var _color: Color = RunaData.color_de_elemento(RunaData.Elemento.FUEGO)
var _tiempo: float = 0.0
var _tick_restante: float = 0.0


func configurar(posicion: Vector2, stats: EstadisticasHechizo) -> void:
	global_position = posicion
	_danio_tick = maxi(roundi(stats.get_danio() * fraccion_danio), 1)
	_color = stats.color
	_fuente = stats.runa


func _ready() -> void:
	z_index = -1 # Debajo de enemigos y proyectiles.


func _physics_process(delta: float) -> void:
	_tiempo += delta
	if _tiempo >= duracion:
		queue_free()
		return
	_tick_restante -= delta
	if _tick_restante <= 0.0:
		_tick_restante = intervalo
		_quemar()
	queue_redraw()


func _quemar() -> void:
	for nodo: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemigo := nodo as Enemy
		if enemigo == null or enemigo.is_dying():
			continue
		if global_position.distance_to(enemigo.global_position) <= radio + enemigo.data.radio:
			var danio := Danio.crear(_danio_tick, RunaData.Elemento.FUEGO)
			danio.fuente = _fuente
			enemigo.recibir_danio(danio)


func _draw() -> void:
	var t: float = clampf(_tiempo / duracion, 0.0, 1.0)
	var aparicion: float = clampf(_tiempo / 0.12, 0.0, 1.0)
	var desvanecer: float = 1.0 - pow(t, 3.0)
	var pulso: float = 1.0 + sin(_tiempo * 9.0) * 0.08
	var r: float = radio * aparicion
	draw_circle(Vector2.ZERO, r, Color(_color.darkened(0.4), 0.45 * desvanecer))
	draw_circle(Vector2.ZERO, r * 0.6 * pulso, Color(_color.r * 1.8, _color.g * 1.2,
			_color.b, 0.5 * desvanecer)) # HDR: brilla con el Glow.
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(_color.r * 2.0, _color.g * 1.4,
			_color.b, 0.8 * desvanecer), 2.0)
