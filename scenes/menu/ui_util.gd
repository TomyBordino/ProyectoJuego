class_name UIUtil
extends RefCounted
## Helpers para armar UI por código (tarjetas de núcleo, filas de mejoras)
## sin repetir la misma configuración de nodos en cada panel.

static func crear_tarjeta(ancho_minimo: float = 260.0) -> Array:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(ancho_minimo, 0.0)
	var margen := MarginContainer.new()
	for lado: String in ["left", "top", "right", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 14)
	var contenido := VBoxContainer.new()
	contenido.add_theme_constant_override(&"separation", 8)
	panel.add_child(margen)
	margen.add_child(contenido)
	return [panel, contenido]


static func crear_label(texto: String, tamanio: int = 16, color: Color = Color.WHITE,
		autowrap: bool = false) -> Label:
	var label := Label.new()
	label.text = texto
	label.add_theme_font_size_override(&"font_size", tamanio)
	label.add_theme_color_override(&"font_color", color)
	if autowrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func limpiar(contenedor: Node) -> void:
	for hijo: Node in contenedor.get_children():
		contenedor.remove_child(hijo)
		hijo.queue_free()
