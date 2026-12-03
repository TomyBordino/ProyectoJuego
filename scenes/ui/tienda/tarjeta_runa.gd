class_name TarjetaRuna
extends PanelContainer
## Tarjeta de una oferta de la tienda (ItemTienda): runa, mejora del
## Núcleo, glifo de habilidad o ranura adicional. Solo muestra datos y avisa
## cuando se presiona "Comprar" o el candado; las reglas viven en TiendaUI.
##
## Badge superior izquierdo:
##   - Runa que fusiona con una tuya: "FUSIÓN → Nv.X" (verde Nv.2, dorado Nv.3).
##   - Mejora del Núcleo: su rareza (Común / Rara / Épica).

signal comprar_presionado
signal bloqueo_cambiado(bloqueada: bool)

const COLOR_EVOLUCION: Color = Color(1.0, 0.8, 0.22)
const COLOR_BADGE_NV2: Color = Color(0.2, 0.75, 0.35)
const COLOR_BADGE_NV3: Color = Color(0.95, 0.72, 0.15)

var _estrellas: EstrellasNivel
var _evolucion: Label
var _badge: PanelContainer
var _badge_label: Label
var _candado: BotonCandado

@onready var _nombre: Label = $Margen/Contenido/Nombre
@onready var _tipo: Label = $Margen/Contenido/Tipo
@onready var _descripcion: Label = $Margen/Contenido/Descripcion
@onready var _stats: Label = $Margen/Contenido/Stats
@onready var _boton_comprar: Button = $Margen/Contenido/BotonComprar


func _ready() -> void:
	_boton_comprar.pressed.connect(comprar_presionado.emit)
	var contenido: VBoxContainer = $Margen/Contenido

	# Cabecera: [badge] ............ [estrellas] [candado]
	var cabecera := HBoxContainer.new()
	contenido.add_child(cabecera)
	contenido.move_child(cabecera, 0)
	_badge = PanelContainer.new()
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_badge_label = Label.new()
	_badge_label.add_theme_font_size_override(&"font_size", 13)
	_badge_label.add_theme_color_override(&"font_color", Color(0.05, 0.05, 0.08))
	_badge.add_child(_badge_label)
	cabecera.add_child(_badge)
	var espacio := Control.new()
	espacio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(espacio)
	_estrellas = EstrellasNivel.new()
	_estrellas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cabecera.add_child(_estrellas)
	_candado = BotonCandado.new()
	_candado.toggled.connect(bloqueo_cambiado.emit)
	cabecera.add_child(_candado)

	_evolucion = Label.new()
	_evolucion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_evolucion.add_theme_font_size_override(&"font_size", 13)
	_evolucion.add_theme_color_override(&"font_color", COLOR_EVOLUCION)
	contenido.add_child(_evolucion)
	contenido.move_child(_evolucion, _stats.get_index() + 1)


## `nivel_fusion` (solo runas): nivel al que subiría tu runa (2 o 3), 0 = no.
## `texto_boton` y `habilitado` los decide TiendaUI (precio, lugar, glifo...).
func mostrar(item: ItemTienda, precio: int, texto_boton: String, habilitado: bool,
		en_oferta: bool = false, nivel_fusion: int = 0) -> void:
	modulate = Color.WHITE
	_candado.show()
	var es_runa: bool = item.tipo == ItemTienda.TipoItemTienda.RUNA
	var resaltada: bool = nivel_fusion > 0 or item.rareza == ItemTienda.Rareza.EPICA
	var estilo: StyleBoxFlat = NivelRunaUI.crear_estilo(1, Color(0.10, 0.10, 0.15, 0.95),
			resaltada)
	if not es_runa:
		estilo.border_color = item.get_color()
	add_theme_stylebox_override(&"panel", estilo)

	_estrellas.visible = es_runa
	_estrellas.nivel = 1
	_nombre.text = item.get_nombre()
	_nombre.add_theme_color_override(&"font_color", item.get_color())
	_tipo.text = item.get_subtitulo()
	if en_oferta:
		_tipo.text += "  ·  ¡OFERTA!"
	_descripcion.text = item.get_descripcion()

	_stats.text = ""
	_evolucion.text = ""
	match item.tipo:
		ItemTienda.TipoItemTienda.RUNA:
			var instancia: RunaInstancia = RunaInstancia.crear(item.runa) # Para describir Nv.1.
			_stats.text = describir_stats(instancia)
			_evolucion.text = describir_evolucion(instancia)
			if nivel_fusion > 0:
				_mostrar_badge("FUSIÓN → Nv.%d" % nivel_fusion, COLOR_BADGE_NV3
						if nivel_fusion >= RunaData.NIVEL_MAXIMO else COLOR_BADGE_NV2)
			else:
				_mostrar_badge("", Color.WHITE)
		ItemTienda.TipoItemTienda.MEJORA_NUCLEO:
			_mostrar_badge(ItemTienda.nombre_rareza(item.rareza).to_upper(),
					ItemTienda.color_rareza(item.rareza))
		_:
			_mostrar_badge("", Color.WHITE)
	_stats.visible = not _stats.text.is_empty()
	_evolucion.visible = not _evolucion.text.is_empty()

	if en_oferta and habilitado and texto_boton.begins_with("Comprar ("):
		texto_boton = "Comprar (%d, antes %d)" % [precio, item.get_costo()]
	_boton_comprar.text = texto_boton
	_boton_comprar.disabled = not habilitado


func mostrar_comprada() -> void:
	modulate = Color(1.0, 1.0, 1.0, 0.35)
	_badge.hide()
	_candado.hide()
	_boton_comprar.text = "Comprada"
	_boton_comprar.disabled = true


func set_bloqueada(bloqueada: bool) -> void:
	_candado.set_pressed_no_signal(bloqueada)
	_candado.queue_redraw()


## Texto vacío = sin badge.
func _mostrar_badge(texto: String, color: Color) -> void:
	_badge.visible = not texto.is_empty()
	if not _badge.visible:
		return
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = color
	estilo.set_corner_radius_all(4)
	estilo.content_margin_left = 6.0
	estilo.content_margin_right = 6.0
	estilo.content_margin_top = 1.0
	estilo.content_margin_bottom = 1.0
	_badge.add_theme_stylebox_override(&"panel", estilo)
	_badge_label.text = texto


static func describir_evolucion(instancia: RunaInstancia) -> String:
	var data: RunaData = instancia.data
	if not data.tiene_evolucion():
		return ""
	var nombre_evo: String = data.get_nombre_para_nivel(RunaData.NIVEL_MAXIMO)
	if instancia.esta_evolucionada():
		return "EVOLUCIONADA: %s" % data.descripcion_evolucion
	return "Evolución Nv.3 (%s): %s" % [nombre_evo, data.descripcion_evolucion]


## Stats de la instancia YA escaladas por su nivel (sin modificadores).
static func describir_stats(instancia: RunaInstancia) -> String:
	var runa: RunaData = instancia.data
	var partes: PackedStringArray = []
	if runa.es_activa():
		var stats: EstadisticasHechizo = instancia.crear_estadisticas()
		var cabecera: String = "Daño %d · Recarga %.2fs · Alcance %d" % [
			stats.danio_base, stats.cooldown, roundi(stats.alcance)]
		if stats.cantidad_proyectiles > 1:
			partes.append("%d proyectiles" % stats.cantidad_proyectiles)
		if stats.rebotes > 0:
			partes.append("%d saltos" % stats.rebotes)
		if stats.perforacion >= 999:
			partes.append("Perfora todo")
		elif stats.perforacion > 0:
			partes.append("Perfora %d" % stats.perforacion)
		if runa.bonus_critico_vs_afectados > 0.0:
			partes.append("+%d%% crít. vs afectados" % roundi(runa.bonus_critico_vs_afectados * 100.0))
		return cabecera if partes.is_empty() else cabecera + "\n" + " · ".join(partes)

	# Mismo escalado que aplicar_modificador() (x1 / x1.5 / x2).
	var f: float = instancia.get_factor_modificador()
	if runa.bonus_proyectiles != 0:
		partes.append("%+d proyectil" % roundi(runa.bonus_proyectiles * f))
	if not is_zero_approx(runa.bonus_danio_porcentaje):
		partes.append("%+d%% daño" % roundi(runa.bonus_danio_porcentaje * f * 100.0))
	if runa.bonus_rebotes != 0:
		partes.append("%+d rebotes" % roundi(runa.bonus_rebotes * f))
	if not is_zero_approx(runa.bonus_cooldown_porcentaje):
		partes.append("%+d%% recarga" % roundi(runa.bonus_cooldown_porcentaje * f * 100.0))
	if runa.bonus_danio_vs_afectados > 0.0:
		partes.append("+%d%% daño vs afectados" % roundi(runa.bonus_danio_vs_afectados * f * 100.0))
	if runa.probabilidad_eco > 0.0:
		partes.append("%d%% eco" % roundi(minf(runa.probabilidad_eco * f, 1.0) * 100.0))
	if runa.costo_vida_por_disparo > 0:
		partes.append("Cuesta %d vida/disparo" % runa.costo_vida_por_disparo)
	return " · ".join(partes)
