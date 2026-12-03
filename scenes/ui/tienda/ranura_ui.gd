class_name RanuraUI
extends Button
## Botón que representa una ranura (del anillo o de la reserva) en la
## tienda. Se crea por código desde TiendaUI. El borde y las estrellas
## indican el nivel: Bronce (1), Plata (2), Oro (3).
## Abajo, el medidor de daño de la última oleada (texto + barra).
## Arriba a la izquierda, un rombo por cada glifo grabado.
## Mientras se elige objetivo para un glifo, la ranura se resalta (válida)
## o se apaga (no válida).

enum ModoGlifo { NINGUNO, OBJETIVO_VALIDO, NO_VALIDO }

const TAMANIO_TEXTO_DANIO: int = 11
const COLOR_OBJETIVO_GLIFO: Color = Color(0.35, 1.0, 0.6)

var _runa: RunaInstancia = null
var _danio: float = -1.0 ## < 0 = no mostrar medidor.
var _porcentaje: float = 0.0
var _modo_glifo: ModoGlifo = ModoGlifo.NINGUNO
var _tiempo: float = 0.0


func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(118, 92)
	# Hasta 8 ranuras + el panel de sinergias deben entrar en 1280 px.
	add_theme_font_size_override(&"font_size", 12)
	clip_text = true
	set_process(false)


## Resaltado mientras TiendaUI espera que elijas una runa para un glifo.
func set_modo_glifo(modo: ModoGlifo) -> void:
	_modo_glifo = modo
	set_process(modo == ModoGlifo.OBJETIVO_VALIDO)
	modulate = Color(1.0, 1.0, 1.0, 0.35) if modo == ModoGlifo.NO_VALIDO else Color.WHITE
	_aplicar_estilos()
	queue_redraw()


func _process(delta: float) -> void:
	_tiempo += delta
	queue_redraw() # Borde que late sobre los objetivos válidos.


## `danio` < 0 oculta el medidor (ranura vacía o modificador).
## `porcentaje`: 0..1 del daño total de la oleada.
func mostrar(runa: RunaInstancia, detalle: String, seleccionada: bool, danio: float = -1.0,
		porcentaje: float = 0.0) -> void:
	_runa = runa
	_danio = danio if runa != null else -1.0
	_porcentaje = clampf(porcentaje, 0.0, 1.0)
	set_pressed_no_signal(seleccionada)
	_aplicar_estilos()
	queue_redraw()
	if runa == null:
		text = "(vacía)"
		tooltip_text = ""
		_set_color_texto(Color(1.0, 1.0, 1.0, 0.35))
		return

	# El nivel ya lo indican las estrellas y el borde: el nombre solo entra en 118 px.
	var titulo: String = runa.get_nombre()
	text = titulo if detalle.is_empty() else "%s\n%s" % [titulo, detalle]
	tooltip_text = "%s · Nivel %d (%s)\n%s\n%s" % [runa.get_nombre(), runa.nivel,
			NivelRunaUI.nombre_de_nivel(runa.nivel), runa.data.descripcion,
			TarjetaRuna.describir_stats(runa)]
	var evolucion: String = TarjetaRuna.describir_evolucion(runa)
	if not evolucion.is_empty():
		tooltip_text += "\n" + evolucion
	if not runa.glifos.is_empty():
		var nombres: PackedStringArray = []
		for glifo: GlifoMejoraData in runa.glifos:
			nombres.append(glifo.nombre)
		tooltip_text += "\nGlifos (%d/%d): %s" % [runa.glifos.size(), RunaInstancia.MAX_GLIFOS,
				", ".join(nombres)]
	if _danio >= 0.0:
		tooltip_text += "\nDaño última ronda: %s (%d%%)" % [formatear_miles(roundi(_danio)),
				roundi(_porcentaje * 100.0)]
	_set_color_texto(runa.get_color())


## Efecto de fusión: escala 1.0 -> 1.25 -> 1.0 con destello dorado.
func destellar() -> void:
	NivelRunaUI.destellar(self)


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
		if _modo_glifo == ModoGlifo.OBJETIVO_VALIDO:
			estilo.border_color = COLOR_OBJETIVO_GLIFO
			estilo.set_border_width_all(3)
		add_theme_stylebox_override(estado, estilo)


func _draw() -> void:
	if _runa != null:
		NivelRunaUI.dibujar_estrellas(self, Vector2(size.x - 5.0, 5.0), _runa.nivel, 5.0)
	if _danio >= 0.0:
		_dibujar_medidor_danio()
	if _runa != null:
		_dibujar_glifos()
	if _modo_glifo == ModoGlifo.OBJETIVO_VALIDO:
		var latido: float = 0.5 + 0.5 * sin(_tiempo * 6.0)
		draw_rect(Rect2(Vector2.ZERO, size).grow(2.0 + latido * 2.0),
				Color(COLOR_OBJETIVO_GLIFO, 0.35 + 0.4 * latido), false, 2.0)


## Un rombo del color de cada glifo grabado (huecos libres en gris).
func _dibujar_glifos() -> void:
	if not _runa.es_activa():
		return
	for i: int in RunaInstancia.MAX_GLIFOS:
		var centro := Vector2(10.0 + i * 12.0, 10.0)
		var puntos: PackedVector2Array = [centro + Vector2(0, -5), centro + Vector2(4, 0),
				centro + Vector2(0, 5), centro + Vector2(-4, 0)]
		if i < _runa.glifos.size():
			draw_colored_polygon(puntos, _runa.glifos[i].color)
		else:
			puntos.append(puntos[0])
			draw_polyline(puntos, Color(1.0, 1.0, 1.0, 0.18), 1.0)


## "Daño ronda: 1.420 (42%)" y una barra fina proporcional al porcentaje.
func _dibujar_medidor_danio() -> void:
	var margen: float = 7.0
	var ancho: float = size.x - margen * 2.0
	var y_barra: float = size.y - 8.0
	var texto: String = "Ronda: %s (%d%%)" % [formatear_miles(roundi(_danio)),
			roundi(_porcentaje * 100.0)]
	var fuente: Font = get_theme_default_font()
	draw_string(fuente, Vector2(margen, y_barra - 4.0), texto, HORIZONTAL_ALIGNMENT_CENTER,
			ancho, TAMANIO_TEXTO_DANIO, Color(1.0, 1.0, 1.0, 0.75))
	draw_rect(Rect2(margen, y_barra, ancho, 3.0), Color(1.0, 1.0, 1.0, 0.12))
	if _porcentaje > 0.0:
		draw_rect(Rect2(margen, y_barra, ancho * _porcentaje, 3.0), _runa.get_color())


## 1420 -> "1.420" (separador de miles en español).
static func formatear_miles(valor: int) -> String:
	var digitos: String = str(absi(valor))
	var resultado: String = ""
	while digitos.length() > 3:
		resultado = "." + digitos.right(3) + resultado
		digitos = digitos.left(digitos.length() - 3)
	return ("-" if valor < 0 else "") + digitos + resultado


func _set_color_texto(color: Color) -> void:
	for estado: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_hover_pressed_color", &"font_focus_color"]:
		add_theme_color_override(estado, color)
