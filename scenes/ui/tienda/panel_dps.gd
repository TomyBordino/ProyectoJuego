class_name PanelDPS
extends VBoxContainer
## Desglose de daño de la última oleada en la tienda: una fila por runa con
## nombre, daño, DPS, % del total, bajas y una barra del color del elemento.
## Recibe el reporte de GestorDeRunas.obtener_reporte_dps().

func actualizar_desglose(reporte: Array[Dictionary], segundos_combate: float) -> void:
	UIUtil.limpiar(self)
	add_theme_constant_override(&"separation", 6)

	add_child(UIUtil.crear_label("DESGLOSE DE DAÑO (ÚLTIMA OLEADA)", 14,
			Color(0.9, 0.9, 1.0)))
	add_child(UIUtil.crear_label("Combate: %.0f s" % segundos_combate, 12,
			Color(1.0, 1.0, 1.0, 0.6)))

	if reporte.is_empty():
		add_child(UIUtil.crear_label("Sin runas activas.", 13, Color(1.0, 1.0, 1.0, 0.6)))
		return

	var total: float = 0.0
	for item: Dictionary in reporte:
		total += float(item["danyo"])

	for item: Dictionary in reporte:
		var color_elem: Color = RunaData.color_de_elemento(item["elemento"])
		var fila := VBoxContainer.new()
		fila.add_theme_constant_override(&"separation", 2)

		var cabecera := HBoxContainer.new()
		var slot: int = item["slot"]
		var origen: String = "Reserva" if slot < 0 else "Ranura %d" % (slot + 1)
		var lbl_nombre := UIUtil.crear_label("[%s] %s" % [origen, item["nombre"]], 13, color_elem)
		lbl_nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl_nombre.clip_text = true
		var lbl_stats := UIUtil.crear_label("%s · %.1f DPS · %.0f%% · %d bajas" % [
			_formatear_numero(item["danyo"]), item["dps"], item["porcentaje"], item["bajas"]],
			12, Color.WHITE)
		cabecera.add_child(lbl_nombre)
		cabecera.add_child(lbl_stats)

		var barra := ProgressBar.new()
		barra.max_value = 100.0
		barra.value = item["porcentaje"]
		barra.show_percentage = false
		barra.custom_minimum_size = Vector2(0, 8)
		var relleno := StyleBoxFlat.new()
		relleno.bg_color = color_elem
		relleno.set_corner_radius_all(3)
		barra.add_theme_stylebox_override(&"fill", relleno)
		var fondo := StyleBoxFlat.new()
		fondo.bg_color = Color(1.0, 1.0, 1.0, 0.08)
		fondo.set_corner_radius_all(3)
		barra.add_theme_stylebox_override(&"background", fondo)

		fila.add_child(cabecera)
		fila.add_child(barra)
		add_child(fila)

	add_child(UIUtil.crear_label("Total: %s" % _formatear_numero(total), 12,
			Color(1.0, 1.0, 1.0, 0.7)))


static func _formatear_numero(valor: float) -> String:
	if valor >= 1_000_000.0:
		return "%.2fM" % (valor / 1_000_000.0)
	if valor >= 1_000.0:
		return "%.1fK" % (valor / 1_000.0)
	return "%d" % int(valor)
