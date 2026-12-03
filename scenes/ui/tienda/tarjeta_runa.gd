class_name TarjetaRuna
extends PanelContainer
## Tarjeta de una oferta en la tienda. Solo muestra datos y avisa cuando se
## presiona "Comprar"; las reglas de compra viven en TiendaUI.
## Las ofertas son plantillas (RunaData) Nivel 1. Si comprarla fusiona con
## una runa tuya, muestra el badge "FUSIÓN": verde si la sube a Nv.2,
## dorado si la lleva a Nv.3 (Evolución).

signal comprar_presionado

const COLOR_EVOLUCION: Color = Color(1.0, 0.8, 0.22)
const COLOR_BADGE_NV2: Color = Color(0.2, 0.75, 0.35)
const COLOR_BADGE_NV3: Color = Color(0.95, 0.72, 0.15)

var _estrellas: EstrellasNivel
var _evolucion: Label
var _badge: PanelContainer
var _badge_label: Label

@onready var _nombre: Label = $Margen/Contenido/Nombre
@onready var _tipo: Label = $Margen/Contenido/Tipo
@onready var _descripcion: Label = $Margen/Contenido/Descripcion
@onready var _stats: Label = $Margen/Contenido/Stats
@onready var _boton_comprar: Button = $Margen/Contenido/BotonComprar


func _ready() -> void:
	_boton_comprar.pressed.connect(comprar_presionado.emit)
	var contenido: VBoxContainer = $Margen/Contenido

	# Cabecera: [badge FUSIÓN] ............ [estrellas]
	var cabecera := HBoxContainer.new()
	contenido.add_child(cabecera)
	contenido.move_child(cabecera, 0)
	_badge = PanelContainer.new()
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

	_evolucion = Label.new()
	_evolucion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_evolucion.add_theme_font_size_override(&"font_size", 13)
	_evolucion.add_theme_color_override(&"font_color", COLOR_EVOLUCION)
	contenido.add_child(_evolucion)
	contenido.move_child(_evolucion, _stats.get_index() + 1)


## `nivel_fusion`: nivel al que subiría tu runa al comprar esta (2 o 3);
## 0 = no fusiona. Si fusiona, se puede comprar aunque no haya lugar.
func mostrar(runa: RunaData, puede_pagar: bool, hay_espacio: bool, precio: int = -1,
		en_oferta: bool = false, nivel_fusion: int = 0) -> void:
	if precio < 0:
		precio = runa.costo
	var fusionable: bool = nivel_fusion > 0
	var instancia: RunaInstancia = RunaInstancia.crear(runa) # Solo para describir Nv.1.
	modulate = Color.WHITE
	add_theme_stylebox_override(&"panel", NivelRunaUI.crear_estilo(1,
			Color(0.10, 0.10, 0.15, 0.95), fusionable))
	_estrellas.nivel = 1
	_mostrar_badge(nivel_fusion)
	_nombre.text = runa.nombre
	_nombre.add_theme_color_override(&"font_color", runa.get_color())
	_tipo.text = ("Activa · %s" % runa.get_nombre_elemento()) if runa.es_activa() else "Modificador"
	if en_oferta:
		_tipo.text += "  ·  ¡OFERTA!"
	_descripcion.text = runa.descripcion
	_stats.text = describir_stats(instancia)
	_evolucion.text = describir_evolucion(instancia)
	_evolucion.visible = not _evolucion.text.is_empty()

	if not hay_espacio:
		_boton_comprar.text = "Reserva llena"
	elif fusionable:
		_boton_comprar.text = "Comprar y fusionar (%d)" % precio
	else:
		_boton_comprar.text = ("Comprar (%d, antes %d)" % [precio, runa.costo]) if en_oferta \
				else "Comprar (%d)" % precio
	_boton_comprar.disabled = not (puede_pagar and hay_espacio)


func mostrar_comprada() -> void:
	modulate = Color(1.0, 1.0, 1.0, 0.35)
	_badge.hide()
	_boton_comprar.text = "Comprada"
	_boton_comprar.disabled = true


## Texto de la evolución: lo que desbloquea en Nv.3, o lo que ya tiene.
## Badge verde (-> Nv.2) o dorado (-> Nv.3). Oculto si no fusiona.
func _mostrar_badge(nivel_fusion: int) -> void:
	_badge.visible = nivel_fusion > 0
	if not _badge.visible:
		return
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = COLOR_BADGE_NV3 if nivel_fusion >= RunaData.NIVEL_MAXIMO else COLOR_BADGE_NV2
	estilo.set_corner_radius_all(4)
	estilo.content_margin_left = 6.0
	estilo.content_margin_right = 6.0
	estilo.content_margin_top = 1.0
	estilo.content_margin_bottom = 1.0
	_badge.add_theme_stylebox_override(&"panel", estilo)
	_badge_label.text = "FUSIÓN → Nv.%d" % nivel_fusion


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
