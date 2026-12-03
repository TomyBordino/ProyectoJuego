class_name EnfoquePrioridad
extends Node2D
## Enfoque de Prioridad (Clic derecho cerca de un enemigo): marca al más
## cercano al cursor (hasta `radio_tolerancia` px) como
## Objetivo Prioritario con una mira. Todas las runas ACTIVAS le disparan
## primero mientras siga vivo y dentro de su alcance (GestorDeRunas).
## - Clic derecho sobre el mismo enemigo o en el vacío: quita la marca.
## Dibuja en coordenadas globales (top_level) siguiendo al objetivo.

signal objetivo_cambiado(enemigo: Enemy)

@export var gestor: GestorDeRunas
## Distancia máxima (px) entre el cursor y el enemigo para marcarlo.
@export var radio_tolerancia: float = 90.0
@export var color_mira: Color = Color(1.0, 0.3, 0.3)
@export var color_fuera_de_alcance: Color = Color(0.6, 0.6, 0.65, 0.6)

## Main lo desactiva fuera del combate (tienda, reliquias).
var activo: bool = true

var _objetivo: Enemy = null
var _tiempo: float = 0.0


func _ready() -> void:
	AccionesJugador.registrar()
	top_level = true
	z_index = 10
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if activo and event.is_action_pressed(AccionesJugador.ENFOQUE_PRIORIDAD):
		var enemigo: Enemy = buscar_enemigo_en(get_global_mouse_position())
		marcar(null if enemigo == _objetivo else enemigo) # Mismo enemigo = desmarcar.
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _objetivo == null:
		return
	if not is_instance_valid(_objetivo) or _objetivo.is_dying():
		limpiar()
		return
	_tiempo += delta
	global_position = _objetivo.global_position
	queue_redraw()


func marcar(enemigo: Enemy) -> void:
	_objetivo = enemigo
	_tiempo = 0.0
	visible = enemigo != null
	if enemigo != null:
		global_position = enemigo.global_position
	if gestor != null:
		gestor.objetivo_prioritario = enemigo
	objetivo_cambiado.emit(enemigo)


func limpiar() -> void:
	if _objetivo != null or visible:
		marcar(null)


func get_objetivo() -> Enemy:
	return _objetivo


## El enemigo vivo más cercano a `punto` dentro de `radio_tolerancia`, o null.
func buscar_enemigo_en(punto: Vector2) -> Enemy:
	var mejor: Enemy = null
	var mejor_distancia: float = INF
	for nodo: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemigo := nodo as Enemy
		if enemigo == null or enemigo.is_dying():
			continue
		var distancia: float = punto.distance_to(enemigo.global_position)
		if distancia <= radio_tolerancia and distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor = enemigo
	return mejor


func _draw() -> void:
	if _objetivo == null or not is_instance_valid(_objetivo):
		return
	var en_alcance: bool = gestor == null or gestor.esta_en_alcance(_objetivo)
	var color: Color = color_fuera_de_alcance
	if en_alcance:
		var latido: float = 1.6 + sin(_tiempo * 8.0) * 0.4 # HDR para el Glow.
		color = Color(color_mira.r * latido, color_mira.g * latido, color_mira.b * latido)

	# Al marcar, la mira "se cierra" sobre el objetivo.
	var cierre: float = 1.0 + 1.2 * (1.0 - clampf(_tiempo / 0.15, 0.0, 1.0))
	var radio: float = (_objetivo.data.radio + 8.0) * cierre
	var giro: float = _tiempo * 1.5
	var largo_esquina: float = deg_to_rad(28.0)

	# 4 corchetes curvos que giran.
	for i: int in 4:
		var centro_arco: float = giro + PI * 0.5 * i + PI * 0.25
		draw_arc(Vector2.ZERO, radio, centro_arco - largo_esquina * 0.5,
				centro_arco + largo_esquina * 0.5, 8, color, 2.5)
	# Cruz: marcas hacia adentro en los 4 puntos cardinales.
	for i: int in 4:
		var dir: Vector2 = Vector2.from_angle(PI * 0.5 * i)
		draw_line(dir * (radio + 6.0), dir * (radio - 6.0), color, 2.0)
	draw_circle(Vector2.ZERO, 2.5, color)
