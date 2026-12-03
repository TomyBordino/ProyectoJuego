class_name BotonCandado
extends Button
## Botón de alternar con un candado dibujado por código (abierto/cerrado),
## sin depender de íconos ni de que la fuente tenga el emoji.

const COLOR_ABIERTO: Color = Color(1.0, 1.0, 1.0, 0.45)
const COLOR_CERRADO: Color = Color(1.0, 0.8, 0.25)


func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(30, 30)
	tooltip_text = "Bloquear: la oferta se conserva al hacer reroll o en la próxima tienda."
	toggled.connect(func(_activo: bool) -> void: queue_redraw())


func _draw() -> void:
	var cerrado: bool = button_pressed
	var color: Color = COLOR_CERRADO if cerrado else COLOR_ABIERTO
	var centro: Vector2 = size * 0.5
	var cuerpo := Rect2(centro.x - 7.0, centro.y - 1.0, 14.0, 10.0)
	draw_rect(cuerpo, color)
	draw_circle(cuerpo.get_center() + Vector2(0.0, -1.0), 1.6, Color(0.1, 0.1, 0.15))
	# Arco del candado: cerrado entra al cuerpo; abierto, desplazado a un lado.
	var centro_arco := Vector2(centro.x + (0.0 if cerrado else 5.0), centro.y - 1.0)
	draw_arc(centro_arco, 5.0, PI, TAU, 12, color, 2.0)
	var x_derecha: float = centro_arco.x + 5.0
	draw_line(Vector2(x_derecha, centro_arco.y), Vector2(x_derecha, centro_arco.y + (0.0 if cerrado else -3.0)),
			color, 2.0)
