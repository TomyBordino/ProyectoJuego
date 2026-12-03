class_name EfectoExplosion
extends Node2D
## Anillo que se expande y desvanece. Se crea por código y se libera solo.

var _radio: float = 60.0
var _color: Color = Color.WHITE
var _duracion: float = 0.3
var _tiempo: float = 0.0


func configurar(posicion: Vector2, radio: float, color: Color, duracion: float = 0.3) -> void:
	position = posicion
	_radio = radio
	_color = color
	_duracion = duracion


func _process(delta: float) -> void:
	_tiempo += delta
	if _tiempo >= _duracion:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t: float = clampf(_tiempo / _duracion, 0.0, 1.0)
	var intensidad: float = 2.5 * (1.0 - t) # HDR para el Glow.
	var color := Color(_color.r * intensidad, _color.g * intensidad, _color.b * intensidad,
			1.0 - t)
	draw_circle(Vector2.ZERO, _radio * t, Color(color, 0.25 * (1.0 - t)))
	draw_arc(Vector2.ZERO, _radio * t, 0.0, TAU, 32, color, 4.0 * (1.0 - t) + 1.0)
