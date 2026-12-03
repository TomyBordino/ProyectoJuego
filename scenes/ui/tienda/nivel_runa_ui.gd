class_name NivelRunaUI
extends RefCounted
## Helpers visuales para el nivel de las runas en la UI:
## - Colores por nivel: Bronce (1), Plata (2), Oro (3).
## - Bordes (StyleBoxFlat) y estrellas dibujadas por código (sin depender
##   de que la fuente tenga el carácter ★).
## - "Juice" de la fusión: destello, texto flotante y un sonido sintetizado
##   (no hay assets de audio todavía).

const COLOR_BRONCE: Color = Color(0.80, 0.50, 0.25)
const COLOR_PLATA: Color = Color(0.80, 0.85, 0.92)
const COLOR_ORO: Color = Color(1.0, 0.80, 0.22)
const COLOR_ESTRELLA_VACIA: Color = Color(1.0, 1.0, 1.0, 0.18)

static var _sonido_fusion: AudioStreamWAV = null


static func color_de_nivel(nivel: int) -> Color:
	match nivel:
		2:
			return COLOR_PLATA
		3:
			return COLOR_ORO
	return COLOR_BRONCE


static func nombre_de_nivel(nivel: int) -> String:
	match nivel:
		2:
			return "Plata"
		3:
			return "Oro"
	return "Bronce"


## Fondo oscuro con borde del color del nivel (más grueso cuanto más alto).
static func crear_estilo(nivel: int, fondo: Color = Color(0.10, 0.10, 0.15, 0.95),
		resaltado: bool = false) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = fondo.lightened(0.12) if resaltado else fondo
	estilo.border_color = color_de_nivel(nivel)
	if resaltado:
		estilo.border_color = estilo.border_color.lightened(0.35)
	estilo.set_border_width_all(nivel + 1 + (1 if resaltado else 0))
	estilo.set_corner_radius_all(6)
	estilo.set_content_margin_all(6.0)
	if nivel >= RunaData.NIVEL_MAXIMO: # Oro: un halo sutil.
		estilo.shadow_color = Color(COLOR_ORO, 0.35)
		estilo.shadow_size = 6
	return estilo


static func crear_estilo_vacio(resaltado: bool = false) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.08, 0.08, 0.12, 0.8)
	estilo.border_color = Color(1.0, 1.0, 1.0, 0.35 if resaltado else 0.12)
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(6)
	estilo.set_content_margin_all(6.0)
	return estilo


## Dibuja NIVEL_MAXIMO estrellas (llenas hasta `nivel`) con su borde
## superior derecho en `esquina`.
static func dibujar_estrellas(lienzo: CanvasItem, esquina: Vector2, nivel: int,
		tamanio: float = 6.0) -> void:
	var paso: float = tamanio * 2.2
	var color: Color = color_de_nivel(nivel)
	for i: int in RunaData.NIVEL_MAXIMO:
		var centro := Vector2(esquina.x - tamanio - paso * (RunaData.NIVEL_MAXIMO - 1 - i),
				esquina.y + tamanio)
		var puntos: PackedVector2Array = _puntos_estrella(centro, tamanio)
		if i < nivel:
			lienzo.draw_colored_polygon(puntos, color)
		else:
			puntos.append(puntos[0])
			lienzo.draw_polyline(puntos, COLOR_ESTRELLA_VACIA, 1.0, true)


static func _puntos_estrella(centro: Vector2, radio: float) -> PackedVector2Array:
	var puntos: PackedVector2Array = []
	for i: int in 10:
		var r: float = radio if i % 2 == 0 else radio * 0.45
		puntos.append(centro + Vector2.from_angle(-PI * 0.5 + PI * 0.2 * i) * r)
	return puntos


# --- Fusión ----------------------------------------------------------------

## Fusión: escala 1.0 -> 1.25 -> 1.0 y destello dorado que se apaga.
static func destellar(control: Control) -> void:
	control.pivot_offset = control.size * 0.5 # Escalar desde el centro.
	control.scale = Vector2.ONE
	var dorado := Color(1.0 + COLOR_ORO.r * 2.0, 1.0 + COLOR_ORO.g * 2.0, 1.0 + COLOR_ORO.b)
	var tween: Tween = control.create_tween()
	# Subida rápida (escala + destello a la vez)...
	tween.tween_property(control, "scale", Vector2.ONE * 1.25, 0.12) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(control, "modulate", dorado, 0.12)
	# ...y vuelta suave a la normalidad.
	tween.tween_property(control, "scale", Vector2.ONE, 0.3) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(control, "modulate", Color.WHITE, 0.45)


## Texto "¡FUSIÓN!" que sube y se desvanece sobre `sobre`.
static func mostrar_texto_flotante(padre: Node, sobre: Control, texto: String,
		color: Color) -> void:
	var label := Label.new()
	label.text = texto
	label.add_theme_font_size_override(&"font_size", 22)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(label)
	label.reset_size()
	# `padre` es un CanvasLayer: posición local = posición en pantalla.
	label.position = sobre.global_position \
			+ Vector2(sobre.size.x * 0.5 - label.size.x * 0.5, -label.size.y)
	var tween: Tween = label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y - 40.0, 0.9) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.35)
	tween.chain().tween_callback(label.queue_free)


## Arpegio ascendente brillante, sintetizado una sola vez y cacheado.
## Nivel 3 suena una octava más arriba.
static func get_sonido_fusion() -> AudioStreamWAV:
	if _sonido_fusion == null:
		_sonido_fusion = _sintetizar_arpegio([523.25, 659.25, 783.99, 1046.5], 0.07, 0.35)
	return _sonido_fusion


static func _sintetizar_arpegio(frecuencias: Array, separacion: float,
		cola: float) -> AudioStreamWAV:
	const MIX_RATE: int = 44100
	var duracion: float = separacion * frecuencias.size() + cola
	var total: int = int(duracion * MIX_RATE)
	var datos := PackedByteArray()
	datos.resize(total * 2)
	for i: int in total:
		var t: float = float(i) / MIX_RATE
		var muestra: float = 0.0
		for n: int in frecuencias.size():
			var inicio: float = separacion * n
			if t < inicio:
				continue
			var local: float = t - inicio
			var envolvente: float = exp(-local * 7.0) * minf(local * 200.0, 1.0)
			var f: float = frecuencias[n]
			# Fundamental + armónico suave = timbre de campanita.
			muestra += (sin(TAU * f * local) + 0.3 * sin(TAU * f * 2.0 * local)) * envolvente
		datos.encode_s16(i * 2, int(clampf(muestra * 0.22, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = datos
	return stream
