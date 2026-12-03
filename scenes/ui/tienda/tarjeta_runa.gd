class_name TarjetaRuna
extends PanelContainer
## Tarjeta de una oferta en la tienda. Solo muestra datos y avisa cuando se
## presiona "Comprar"; las reglas de compra viven en TiendaUI.

signal comprar_presionado

@onready var _nombre: Label = $Margen/Contenido/Nombre
@onready var _tipo: Label = $Margen/Contenido/Tipo
@onready var _descripcion: Label = $Margen/Contenido/Descripcion
@onready var _stats: Label = $Margen/Contenido/Stats
@onready var _boton_comprar: Button = $Margen/Contenido/BotonComprar


func _ready() -> void:
	_boton_comprar.pressed.connect(comprar_presionado.emit)


func mostrar(runa: RunaData, puede_pagar: bool, hay_espacio: bool, precio: int = -1,
		en_oferta: bool = false) -> void:
	if precio < 0:
		precio = runa.costo
	modulate = Color.WHITE
	_nombre.text = runa.nombre
	_nombre.add_theme_color_override(&"font_color", runa.get_color())
	_tipo.text = ("Activa · %s" % runa.get_nombre_elemento()) if runa.es_activa() else "Modificador"
	if en_oferta:
		_tipo.text += "  ·  ¡OFERTA!"
	_descripcion.text = runa.descripcion
	_stats.text = describir_stats(runa)

	if not hay_espacio:
		_boton_comprar.text = "Reserva llena"
	else:
		_boton_comprar.text = ("Comprar (%d, antes %d)" % [precio, runa.costo]) if en_oferta \
				else "Comprar (%d)" % precio
	_boton_comprar.disabled = not (puede_pagar and hay_espacio)


func mostrar_comprada() -> void:
	modulate = Color(1.0, 1.0, 1.0, 0.35)
	_boton_comprar.text = "Comprada"
	_boton_comprar.disabled = true


static func describir_stats(runa: RunaData) -> String:
	var partes: PackedStringArray = []
	if runa.es_activa():
		var cabecera: String = "Daño %d · Recarga %.1fs · Alcance %d" % [
			runa.danio_base, runa.cooldown, roundi(runa.alcance)]
		if runa.cantidad_proyectiles > 1:
			partes.append("%d proyectiles" % runa.cantidad_proyectiles)
		if runa.rebotes > 0:
			partes.append("%d saltos" % runa.rebotes)
		if runa.perforacion > 0:
			partes.append("Perfora %d" % runa.perforacion)
		if runa.bonus_critico_vs_afectados > 0.0:
			partes.append("+%d%% crít. vs afectados" % roundi(runa.bonus_critico_vs_afectados * 100.0))
		return cabecera if partes.is_empty() else cabecera + "\n" + " · ".join(partes)

	if runa.bonus_proyectiles != 0:
		partes.append("%+d proyectil" % runa.bonus_proyectiles)
	if not is_zero_approx(runa.bonus_danio_porcentaje):
		partes.append("%+d%% daño" % roundi(runa.bonus_danio_porcentaje * 100.0))
	if runa.bonus_rebotes != 0:
		partes.append("%+d rebotes" % runa.bonus_rebotes)
	if not is_zero_approx(runa.bonus_cooldown_porcentaje):
		partes.append("%+d%% recarga" % roundi(runa.bonus_cooldown_porcentaje * 100.0))
	if runa.bonus_danio_vs_afectados > 0.0:
		partes.append("+%d%% daño vs afectados" % roundi(runa.bonus_danio_vs_afectados * 100.0))
	if runa.probabilidad_eco > 0.0:
		partes.append("%d%% eco" % roundi(runa.probabilidad_eco * 100.0))
	if runa.costo_vida_por_disparo > 0:
		partes.append("Cuesta %d vida/disparo" % runa.costo_vida_por_disparo)
	return " · ".join(partes)
