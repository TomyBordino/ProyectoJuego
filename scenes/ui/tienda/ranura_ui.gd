class_name RanuraUI
extends Button
## Botón que representa una ranura (del anillo o de la reserva) en la
## tienda. Se crea por código desde TiendaUI. El borde y las estrellas
## indican el nivel: Bronce (1), Plata (2), Oro (3).

var _runa: RunaData = null


func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(140, 72)


func mostrar(runa: RunaData, detalle: String, seleccionada: bool) -> void:
	_runa = runa
	set_pressed_no_signal(seleccionada)
	_aplicar_estilos()
	queue_redraw()
	if runa == null:
		text = "(vacía)"
		tooltip_text = ""
		_set_color_texto(Color(1.0, 1.0, 1.0, 0.35))
		return

	var titulo: String = "%s  Nv.%d" % [runa.nombre, runa.nivel]
	text = titulo if detalle.is_empty() else "%s\n%s" % [titulo, detalle]
	tooltip_text = "%s · Nivel %d (%s)\n%s\n%s" % [runa.nombre, runa.nivel,
			NivelRunaUI.nombre_de_nivel(runa.nivel), runa.descripcion,
			TarjetaRuna.describir_stats(runa)]
	_set_color_texto(runa.get_color())


## Efecto de fusión: destello y rebote.
func destellar() -> void:
	if _runa != null:
		NivelRunaUI.destellar(self, _runa.nivel)


func _aplicar_estilos() -> void:
	for estado: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus",
			&"disabled"]:
		var resaltado: bool = estado in [&"hover", &"pressed", &"hover_pressed"]
		var estilo: StyleBoxFlat
		if _runa == null:
			estilo = NivelRunaUI.crear_estilo_vacio(resaltado)
		else:
			estilo = NivelRunaUI.crear_estilo(_runa.nivel, Color(0.10, 0.10, 0.15, 0.95),
					resaltado)
		add_theme_stylebox_override(estado, estilo)


func _draw() -> void:
	if _runa != null:
		NivelRunaUI.dibujar_estrellas(self, Vector2(size.x - 5.0, 5.0), _runa.nivel, 5.0)


func _set_color_texto(color: Color) -> void:
	for estado: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_hover_pressed_color", &"font_focus_color"]:
		add_theme_color_override(estado, color)
