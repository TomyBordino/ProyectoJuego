class_name RanuraUI
extends Button
## Botón que representa una ranura (del anillo o de la reserva) en la
## tienda. Se crea por código desde TiendaUI.

func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(128, 64)


func mostrar(runa: RunaData, detalle: String, seleccionada: bool) -> void:
	set_pressed_no_signal(seleccionada)
	if runa == null:
		text = "(vacía)"
		tooltip_text = ""
		_set_color_texto(Color(1.0, 1.0, 1.0, 0.35))
		return

	text = runa.nombre if detalle.is_empty() else "%s\n%s" % [runa.nombre, detalle]
	tooltip_text = "%s\n%s" % [runa.descripcion, TarjetaRuna.describir_stats(runa)]
	_set_color_texto(runa.get_color())


func _set_color_texto(color: Color) -> void:
	for estado: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_hover_pressed_color", &"font_focus_color"]:
		add_theme_color_override(estado, color)
