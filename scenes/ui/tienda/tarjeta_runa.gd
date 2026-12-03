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


func mostrar(runa: RunaData, puede_pagar: bool, hay_espacio: bool) -> void:
	modulate = Color.WHITE
	_nombre.text = runa.nombre
	_nombre.add_theme_color_override(&"font_color", runa.get_color())
	_tipo.text = ("Activa · %s" % runa.get_nombre_elemento()) if runa.es_activa() else "Modificador"
	_descripcion.text = runa.descripcion
	_stats.text = describir_stats(runa)

	if not hay_espacio:
		_boton_comprar.text = "Reserva llena"
	else:
		_boton_comprar.text = "Comprar (%d)" % runa.costo
	_boton_comprar.disabled = not (puede_pagar and hay_espacio)


func mostrar_comprada() -> void:
	modulate = Color(1.0, 1.0, 1.0, 0.35)
	_boton_comprar.text = "Comprada"
	_boton_comprar.disabled = true


static func describir_stats(runa: RunaData) -> String:
	if runa.es_activa():
		return "Daño %d · Recarga %.1fs\nProyectiles %d · Rebotes %d" % [
			runa.danio_base, runa.cooldown, runa.cantidad_proyectiles, runa.rebotes]

	var partes: PackedStringArray = []
	if runa.bonus_proyectiles != 0:
		partes.append("%+d proyectil" % runa.bonus_proyectiles)
	if not is_zero_approx(runa.bonus_danio_porcentaje):
		partes.append("%+d%% daño" % roundi(runa.bonus_danio_porcentaje * 100.0))
	if runa.bonus_rebotes != 0:
		partes.append("%+d rebote" % runa.bonus_rebotes)
	return " · ".join(partes)
