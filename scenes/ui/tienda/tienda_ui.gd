class_name TiendaUI
extends CanvasLayer
## Tienda entre oleadas.
##
## - 3 ofertas aleatorias del catálogo `runas_disponibles`.
## - Reroll con costo creciente (se reinicia en cada visita).
## - Barra del anillo + reserva: clic en una runa para seleccionarla y clic
##   en otra ranura para moverla/intercambiarla. "Vender" devuelve Esencia.
##
## No guarda estado de la run: lee y escribe en EstadoPartida y
## GestorDeRunas, que recibe en configurar().

signal siguiente_oleada_presionada

enum Origen { NINGUNO, ANILLO, RESERVA }

const ESCENA_TARJETA: PackedScene = preload("res://scenes/ui/tienda/tarjeta_runa.tscn")

@export var runas_disponibles: Array[RunaData] = []
@export var cantidad_ofertas: int = 3
## Barato al principio y +2 por uso: micro-decisiones de riesgo/recompensa.
## Se reinicia en cada visita a la tienda.
@export var costo_reroll_inicial: int = 2
@export var incremento_costo_reroll: int = 2
@export_range(0.0, 1.0, 0.05) var porcentaje_venta: float = 0.5
## Descuento de una oferta especial (0.5 = mitad de precio).
@export_range(0.0, 0.9, 0.05) var descuento_oferta: float = 0.5

## Probabilidad por tarjeta de salir en oferta. La fija Main desde la
## mejora permanente "Favor del Mercader".
var probabilidad_oferta: float = 0.0

var _estado: EstadoPartida
var _gestor_runas: GestorDeRunas
var _ofertas: Array[RunaData] = [] ## null = ya comprada.
var _en_oferta: Array[bool] = []
var _costo_reroll: int = 0
var _sel_origen: Origen = Origen.NINGUNO
var _sel_indice: int = -1
var _tarjetas: Array[TarjetaRuna] = []
var _ranuras_anillo: Array[RanuraUI] = []
var _ranuras_reserva: Array[RanuraUI] = []

@onready var _titulo: Label = %Titulo
@onready var _esencia_label: Label = %EsenciaLabel
@onready var _contenedor_tarjetas: HBoxContainer = %Tarjetas
@onready var _contenedor_anillo: HBoxContainer = %Anillo
@onready var _contenedor_reserva: HBoxContainer = %Reserva
@onready var _info: Label = %Info
@onready var _boton_reroll: Button = %BotonReroll
@onready var _boton_vender: Button = %BotonVender
@onready var _boton_siguiente: Button = %BotonSiguiente


func _ready() -> void:
	_boton_reroll.pressed.connect(_on_reroll_presionado)
	_boton_vender.pressed.connect(_on_vender_presionado)
	_boton_siguiente.pressed.connect(siguiente_oleada_presionada.emit)


## Llamar una vez desde Main antes de abrir la tienda.
func configurar(estado: EstadoPartida, gestor_runas: GestorDeRunas) -> void:
	_estado = estado
	_gestor_runas = gestor_runas
	_estado.esencia_cambiada.connect(func(_esencia: int) -> void: _refrescar())

	for i: int in cantidad_ofertas:
		var tarjeta := ESCENA_TARJETA.instantiate() as TarjetaRuna
		_contenedor_tarjetas.add_child(tarjeta)
		tarjeta.comprar_presionado.connect(_on_comprar_presionado.bind(i))
		_tarjetas.append(tarjeta)

	_ranuras_anillo = _crear_ranuras(_contenedor_anillo, _gestor_runas.cantidad_ranuras, Origen.ANILLO)
	_ranuras_reserva = _crear_ranuras(_contenedor_reserva, _estado.tamanio_reserva, Origen.RESERVA)


func abrir(oleada_superada: int) -> void:
	_titulo.text = "Oleada %d superada" % oleada_superada
	_costo_reroll = costo_reroll_inicial
	_deseleccionar()
	_generar_ofertas()
	show()
	_refrescar()


func cerrar() -> void:
	_deseleccionar()
	hide()


func get_precio_venta(runa: RunaData) -> int:
	return floori(runa.costo * porcentaje_venta)


# --- Ofertas ---------------------------------------------------------------

func _generar_ofertas() -> void:
	_ofertas.clear()
	_en_oferta.clear()
	if runas_disponibles.is_empty():
		push_warning("TiendaUI: 'runas_disponibles' está vacío.")
		return
	var bolsa: Array = []
	for i: int in cantidad_ofertas:
		if bolsa.is_empty(): # Sin repetidos mientras el catálogo alcance.
			bolsa = runas_disponibles.duplicate()
			bolsa.shuffle()
		_ofertas.append(bolsa.pop_back() as RunaData)
		_en_oferta.append(randf() < probabilidad_oferta)


func get_precio_oferta(indice: int) -> int:
	var runa: RunaData = _ofertas[indice]
	if runa == null:
		return 0
	return roundi(runa.costo * (1.0 - descuento_oferta)) if _en_oferta[indice] else runa.costo


func _on_comprar_presionado(indice: int) -> void:
	if indice >= _ofertas.size() or _ofertas[indice] == null:
		return
	var runa: RunaData = _ofertas[indice]
	var libre: int = _estado.indice_reserva_libre()
	if libre == -1 or not _estado.gastar_esencia(get_precio_oferta(indice)):
		return
	_ofertas[indice] = null
	_estado.set_runa_reserva(libre, runa)
	_refrescar()


func _on_reroll_presionado() -> void:
	if not _estado.gastar_esencia(_costo_reroll):
		return
	_costo_reroll += incremento_costo_reroll
	_generar_ofertas()
	_refrescar()


# --- Anillo y reserva --------------------------------------------------------

func _crear_ranuras(contenedor: HBoxContainer, cantidad: int, origen: Origen) -> Array[RanuraUI]:
	var creadas: Array[RanuraUI] = []
	for i: int in cantidad:
		var ranura := RanuraUI.new()
		ranura.pressed.connect(_on_ranura_presionada.bind(origen, i))
		contenedor.add_child(ranura)
		creadas.append(ranura)
	return creadas


func _on_ranura_presionada(origen: Origen, indice: int) -> void:
	if _sel_origen == Origen.NINGUNO:
		if _obtener(origen, indice) != null:
			_sel_origen = origen
			_sel_indice = indice
	elif _sel_origen == origen and _sel_indice == indice:
		_deseleccionar()
	else:
		_intercambiar(_sel_origen, _sel_indice, origen, indice)
		_deseleccionar()
	_refrescar()


func _on_vender_presionado() -> void:
	var runa: RunaData = _obtener(_sel_origen, _sel_indice)
	if runa == null:
		return
	_poner(_sel_origen, _sel_indice, null)
	_deseleccionar()
	_estado.agregar_esencia(get_precio_venta(runa)) # Dispara _refrescar().
	_refrescar()


func _intercambiar(origen_a: Origen, indice_a: int, origen_b: Origen, indice_b: int) -> void:
	if origen_a == Origen.ANILLO and origen_b == Origen.ANILLO:
		_gestor_runas.intercambiar_ranuras(indice_a, indice_b)
		return
	var runa_a: RunaData = _obtener(origen_a, indice_a)
	var runa_b: RunaData = _obtener(origen_b, indice_b)
	_poner(origen_a, indice_a, runa_b)
	_poner(origen_b, indice_b, runa_a)


func _obtener(origen: Origen, indice: int) -> RunaData:
	match origen:
		Origen.ANILLO:
			return _gestor_runas.get_runa(indice)
		Origen.RESERVA:
			return _estado.get_runa_reserva(indice)
	return null


func _poner(origen: Origen, indice: int, runa: RunaData) -> void:
	match origen:
		Origen.ANILLO:
			if runa == null:
				_gestor_runas.desequipar_runa(indice)
			else:
				_gestor_runas.equipar_runa(runa, indice)
		Origen.RESERVA:
			_estado.set_runa_reserva(indice, runa)


func _deseleccionar() -> void:
	_sel_origen = Origen.NINGUNO
	_sel_indice = -1


func _esta_seleccionada(origen: Origen, indice: int) -> bool:
	return _sel_origen == origen and _sel_indice == indice


## Texto bajo cada ranura del anillo con sus stats FINALES (ya modificadas).
func _describir_ranura_anillo(indice: int) -> String:
	var runa: RunaData = _gestor_runas.get_runa(indice)
	if runa == null:
		return ""
	if runa.es_activa():
		var stats: EstadisticasHechizo = _gestor_runas.get_estadisticas(indice)
		var texto: String = "%d daño x%d · %.1fs" % [stats.get_danio(),
				stats.cantidad_proyectiles, stats.get_cooldown()]
		if stats.rebotes > 0:
			texto += " · reb %d" % stats.rebotes
		return texto
	var nombres: PackedStringArray = []
	for destino: int in _gestor_runas.get_ranuras_potenciadas(indice):
		nombres.append(_gestor_runas.get_runa(destino).nombre)
	if nombres.is_empty():
		return "(sin efecto)"
	return "« " + " / ".join(nombres)


# --- Render ----------------------------------------------------------------

func _refrescar() -> void:
	if _estado == null or not visible:
		return

	_esencia_label.text = "Esencia: %d" % _estado.esencia
	var hay_espacio: bool = _estado.indice_reserva_libre() != -1

	for i: int in _tarjetas.size():
		var runa: RunaData = _ofertas[i] if i < _ofertas.size() else null
		if runa == null:
			_tarjetas[i].mostrar_comprada()
		else:
			var precio: int = get_precio_oferta(i)
			_tarjetas[i].mostrar(runa, _estado.puede_pagar(precio), hay_espacio, precio,
					_en_oferta[i])

	for i: int in _ranuras_anillo.size():
		_ranuras_anillo[i].mostrar(_gestor_runas.get_runa(i), _describir_ranura_anillo(i),
				_esta_seleccionada(Origen.ANILLO, i))
	for i: int in _ranuras_reserva.size():
		_ranuras_reserva[i].mostrar(_estado.get_runa_reserva(i), "",
				_esta_seleccionada(Origen.RESERVA, i))

	_boton_reroll.text = "Reroll (%d)" % _costo_reroll
	_boton_reroll.disabled = not _estado.puede_pagar(_costo_reroll)

	var seleccionada: RunaData = _obtener(_sel_origen, _sel_indice)
	_boton_vender.disabled = seleccionada == null
	_boton_vender.text = "Vender" if seleccionada == null \
			else "Vender (+%d)" % get_precio_venta(seleccionada)

	if seleccionada != null:
		_info.text = "«%s» seleccionada: hacé clic en otra ranura para moverla o intercambiarla." \
				% seleccionada.nombre
	else:
		_info.text = "Clic en una runa para seleccionarla. Un MODIFICADOR potencia a la runa " \
				+ "ACTIVA a su izquierda; la última ranura del anillo conecta con la primera."
