class_name TarjetaRuna
extends PanelContainer
## Tarjeta de una oferta en la tienda. Solo muestra datos y avisa cuando se
## presiona "Comprar"; las reglas de compra viven en TiendaUI.
## El borde y las estrellas muestran el nivel (las ofertas son Nivel 1).

signal comprar_presionado

const COLOR_EVOLUCION: Color = Color(1.0, 0.8, 0.22)

var _estrellas: EstrellasNivel
var _evolucion: Label

@onready var _nombre: Label = $Margen/Contenido/Nombre
@onready var _tipo: Label = $Margen/Contenido/Tipo
@onready var _descripcion: Label = $Margen/Contenido/Descripcion
@onready var _stats: Label = $Margen/Contenido/Stats
@onready var _boton_comprar: Button = $Margen/Contenido/BotonComprar


func _ready() -> void:
	_boton_comprar.pressed.connect(comprar_presionado.emit)
	var contenido: VBoxContainer = $Margen/Contenido
	_estrellas = EstrellasNivel.new()
	_estrellas.size_flags_horizontal = Control.SIZE_SHRINK_END
	contenido.add_child(_estrellas)
	contenido.move_child(_estrellas, 0)
	_evolucion = Label.new()
	_evolucion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_evolucion.add_theme_font_size_override(&"font_size", 13)
	_evolucion.add_theme_color_override(&"font_color", COLOR_EVOLUCION)
	contenido.add_child(_evolucion)
	contenido.move_child(_evolucion, _stats.get_index() + 1)


## `fusionable`: el jugador ya tiene una copia de este nivel, así que al
## comprarla se fusiona (aunque la reserva esté llena).
func mostrar(runa: RunaData, puede_pagar: bool, hay_espacio: bool, precio: int = -1,
		en_oferta: bool = false, fusionable: bool = false) -> void:
	if precio < 0:
		precio = runa.costo
	modulate = Color.WHITE
	add_theme_stylebox_override(&"panel", NivelRunaUI.crear_estilo(runa.nivel,
			Color(0.10, 0.10, 0.15, 0.95), fusionable))
	_estrellas.nivel = runa.nivel
	_nombre.text = runa.nombre
	_nombre.add_theme_color_override(&"font_color", runa.get_color())
	_tipo.text = ("Activa · %s" % runa.get_nombre_elemento()) if runa.es_activa() else "Modificador"
	if en_oferta:
		_tipo.text += "  ·  ¡OFERTA!"
	if fusionable:
		_tipo.text += "  ·  ¡FUSIONA!"
	_descripcion.text = runa.descripcion
	_stats.text = describir_stats(runa)
	_evolucion.text = describir_evolucion(runa)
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
	_boton_comprar.text = "Comprada"
	_boton_comprar.disabled = true


## Texto de la evolución: lo que desbloquea en Nv.3, o lo que ya tiene.
static func describir_evolucion(runa: RunaData) -> String:
	if not runa.es_activa() or runa.evolucion == RunaData.Evolucion.NINGUNA:
		return ""
	if runa.esta_evolucionada():
		return "EVOLUCIONADA: %s" % runa.descripcion_evolucion
	return "Evolución (Nv.3): %s" % runa.descripcion_evolucion


## Stats base de la runa YA escaladas por su nivel (sin modificadores).
static func describir_stats(runa: RunaData) -> String:
	var partes: PackedStringArray = []
	if runa.es_activa():
		var stats: EstadisticasHechizo = runa.crear_estadisticas()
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
	var f: float = runa.get_factor_modificador()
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
