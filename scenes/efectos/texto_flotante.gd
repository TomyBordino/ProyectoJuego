class_name TextoFlotante
extends Node2D
## Texto que aparece con un "pop", sube y se desvanece (p. ej. "¡NIVEL UP!").
## El color va por `modulate`, así puede superar 1.0 y brillar con el Glow.

var _label: Label


func mostrar(posicion: Vector2, texto: String, color_hdr: Color, tamano: int = 26,
		duracion: float = 1.1, subida: float = 48.0) -> void:
	global_position = posicion
	z_index = 20
	_label = Label.new()
	_label.text = texto
	_label.add_theme_font_size_override(&"font_size", tamano)
	_label.add_theme_constant_override(&"outline_size", 6)
	_label.add_theme_color_override(&"font_outline_color", Color(0.05, 0.03, 0.0))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	_label.reset_size()
	_label.position = -_label.size * 0.5
	_label.pivot_offset = _label.size * 0.5
	modulate = color_hdr
	_label.scale = Vector2.ONE * 0.4

	var tween: Tween = create_tween()
	tween.tween_property(_label, ^"scale", Vector2.ONE * 1.2, 0.12) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_label, ^"scale", Vector2.ONE, 0.1)
	tween.parallel().tween_property(self, ^"position:y", position.y - subida, duracion) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, ^"modulate:a", 0.0, duracion * 0.4) \
			.set_delay(duracion * 0.6)
	tween.tween_callback(queue_free)
