class_name TiendaUI
extends CanvasLayer
## Tienda entre oleadas.
##
## - 3 ofertas aleatorias del catálogo `runas_disponibles` (plantillas).
## - Reroll con costo creciente (se reinicia en cada visita).
## - Barra del anillo + reserva: clic en una runa para seleccionarla y clic
##   en otra ranura para moverla/intercambiarla. "Vender" devuelve Esencia.
## - FUSIÓN: si una oferta tiene el mismo `id` que una runa tuya de Nv.1 o
##   Nv.2 (primero el anillo, después la reserva), la tarjeta muestra el
##   badge "FUSIÓN" y se puede comprar aunque no haya lugar: la copia se
##   absorbe y la runa sube un nivel. Dos instancias repetidas que ya tengas
##   también se fusionan solas.
## - Al recibir `runa_fusionada` (de GestorDeRunas o EstadoPartida) la
##   ranura hace un Tween de escala 1.0 -> 1.25 -> 1.0 con destello dorado.
##
## Lo equipado y la reserva son RunaInstancia; las ofertas son RunaData.
## No guarda estado de la run: lee y escribe en EstadoPartida y
## GestorDeRunas, que recibe en configurar().

signal siguiente_oleada_presionada

enum Origen { NINGUNO, ANILLO, RESERVA }

const ESCENA_TARJETA: PackedScene = preload("res://scenes/ui/tienda/tarjeta_runa.tscn")
## Una ubicación es Vector2i(Origen, índice).
const SIN_UBICACION: Vector2i = Vector2i(-1, -1)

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
## Fusiones que esperan su animación tras el próximo refresco.
var _destellos_pendientes: Array[Vector2i] = []
var _sonido_fusion: AudioStreamPlayer
## Runas que estaban en el anillo al terminar la oleada (medidor de daño).
var _runas_de_la_oleada: Array[RunaInstancia] = []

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
	_sonido_fusion = AudioStreamPlayer.new()
	_sonido_fusion.stream = NivelRunaUI.get_sonido_fusion()
	_sonido_fusion.volume_db = -6.0
	_sonido_fusion.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sonido_fusion)


## Llamar una vez desde Main antes de abrir la tienda.
func configurar(estado: EstadoPartida, gestor_runas: GestorDeRunas) -> void:
	_estado = estado
	_gestor_runas = gestor_runas
	_estado.esencia_cambiada.connect(func(_esencia: int) -> void: _refrescar())
	_gestor_runas.runa_fusionada.connect(_on_runa_fusionada.bind(Origen.ANILLO))
	_estado.runa_fusionada.connect(_on_runa_fusionada.bind(Origen.RESERVA))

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
	_runas_de_la_oleada = _gestor_runas.get_runas_equipadas()
	_generar_ofertas()
	show()
	_resolver_fusiones() # Por si el kit inicial ya trae copias repetidas.
	_refrescar()


func cerrar() -> void:
	_deseleccionar()
	hide()


## Una runa fusionada vale lo que las copias que la formaron.
func get_precio_venta(runa: RunaInstancia) -> int:
	return floori(runa.data.costo * runa.copias * porcentaje_venta)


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
	var plantilla: RunaData = _ofertas[indice]
	var destino: Vector2i = _buscar_destino_fusion(plantilla)
	var libre: int = _estado.indice_reserva_libre()
	if destino == SIN_UBICACION and libre == -1:
		return # Sin lugar y sin fusión posible.
	if not _estado.gastar_esencia(get_precio_oferta(indice)):
		return
	_ofertas[indice] = null
	if destino != SIN_UBICACION:
		_fusionar_en(destino, 1) # La copia se absorbe: no ocupa lugar.
	else:
		_estado.set_runa_reserva(libre, RunaInstancia.crear(plantilla))
	_resolver_fusiones()
	_refrescar()


func _on_reroll_presionado() -> void:
	if not _estado.gastar_esencia(_costo_reroll):
		return
	_costo_reroll += incremento_costo_reroll
	_generar_ofertas()
	_refrescar()


# --- Fusión ------------------------------------------------------------------

## Dónde se absorbería una copia de `plantilla`: la primera runa con el
## mismo id y Nv.1 o Nv.2, priorizando el anillo. SIN_UBICACION si no hay.
func _buscar_destino_fusion(plantilla: RunaData) -> Vector2i:
	if plantilla == null:
		return SIN_UBICACION
	var ranura: int = _gestor_runas.buscar_ranura_fusionable(plantilla)
	if ranura != -1:
		return Vector2i(Origen.ANILLO, ranura)
	var indice: int = _estado.buscar_reserva_fusionable(plantilla)
	if indice != -1:
		return Vector2i(Origen.RESERVA, indice)
	return SIN_UBICACION


## La runa en `ubicacion` absorbe `copias` copias. GestorDeRunas o
## EstadoPartida emiten `runa_fusionada`, que dispara la animación.
func _fusionar_en(ubicacion: Vector2i, copias: int) -> void:
	match ubicacion.x:
		Origen.ANILLO:
			_gestor_runas.fusionar_en_ranura(ubicacion.y, copias)
		Origen.RESERVA:
			_estado.fusionar_en_reserva(ubicacion.y, copias)


## Si tenés dos instancias con el mismo id (ninguna en Nv.3), la primera
## (anillo antes que reserva) absorbe a la otra. Repite hasta que no quede
## ningún par.
func _resolver_fusiones() -> void:
	var hubo_fusion: bool = true
	while hubo_fusion:
		hubo_fusion = _fusionar_primer_par()


func _fusionar_primer_par() -> bool:
	var ubicaciones: Array[Vector2i] = _get_ubicaciones_ocupadas()
	for a: int in ubicaciones.size():
		var runa_a: RunaInstancia = _obtener_en(ubicaciones[a])
		for b: int in range(a + 1, ubicaciones.size()):
			var runa_b: RunaInstancia = _obtener_en(ubicaciones[b])
			if runa_a.puede_fusionarse_con(runa_b):
				_poner(ubicaciones[b].x as Origen, ubicaciones[b].y, null)
				_fusionar_en(ubicaciones[a], runa_b.copias)
				return true
	return false


## Primero el anillo, después la reserva.
func _get_ubicaciones_ocupadas() -> Array[Vector2i]:
	var ubicaciones: Array[Vector2i] = []
	for i: int in _gestor_runas.cantidad_ranuras:
		if _gestor_runas.get_runa(i) != null:
			ubicaciones.append(Vector2i(Origen.ANILLO, i))
	for i: int in _estado.reserva.size():
		if _estado.get_runa_reserva(i) != null:
			ubicaciones.append(Vector2i(Origen.RESERVA, i))
	return ubicaciones


func _obtener_en(ubicacion: Vector2i) -> RunaInstancia:
	return _obtener(ubicacion.x as Origen, ubicacion.y)


## Señal `runa_fusionada` de GestorDeRunas (ANILLO) o EstadoPartida
## (RESERVA). La animación espera al refresco para que la ranura ya muestre
## el nivel nuevo.
func _on_runa_fusionada(indice: int, _runa: RunaInstancia, origen: Origen) -> void:
	if _sel_origen != Origen.NINGUNO:
		_deseleccionar() # La selección pudo haber desaparecido.
	_destellos_pendientes.append(Vector2i(origen, indice))


## Tween de escala 1.0 -> 1.25 -> 1.0 + destello dorado, texto flotante y
## sonido sobre cada ranura recién fusionada.
func _reproducir_destellos() -> void:
	if _destellos_pendientes.is_empty():
		return
	for ubicacion: Vector2i in _destellos_pendientes:
		var lista: Array[RanuraUI] = _ranuras_anillo if ubicacion.x == Origen.ANILLO \
				else _ranuras_reserva
		var runa: RunaInstancia = _obtener_en(ubicacion)
		if ubicacion.y >= lista.size() or runa == null:
			continue
		var ranura: RanuraUI = lista[ubicacion.y]
		ranura.destellar()
		var texto: String = "¡EVOLUCIÓN!" if runa.esta_evolucionada() \
				else "¡FUSIÓN! Nv.%d" % runa.nivel
		NivelRunaUI.mostrar_texto_flotante(self, ranura, texto,
				NivelRunaUI.color_de_nivel(runa.nivel))
	_sonido_fusion.pitch_scale = 1.0 if _destellos_pendientes.size() == 1 else 1.25
	_sonido_fusion.play()
	_destellos_pendientes.clear()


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
	var runa: RunaInstancia = _obtener(_sel_origen, _sel_indice)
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
	var runa_a: RunaInstancia = _obtener(origen_a, indice_a)
	var runa_b: RunaInstancia = _obtener(origen_b, indice_b)
	_poner(origen_a, indice_a, runa_b)
	_poner(origen_b, indice_b, runa_a)


func _obtener(origen: Origen, indice: int) -> RunaInstancia:
	match origen:
		Origen.ANILLO:
			return _gestor_runas.get_runa(indice)
		Origen.RESERVA:
			return _estado.get_runa_reserva(indice)
	return null


func _poner(origen: Origen, indice: int, runa: RunaInstancia) -> void:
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
	var runa: RunaInstancia = _gestor_runas.get_runa(indice)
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
		nombres.append(_gestor_runas.get_runa(destino).get_nombre())
	if nombres.is_empty():
		return "(sin efecto)"
	return "« " + " / ".join(nombres)


# --- Medidor de daño --------------------------------------------------------

## Las ACTIVAS siempre muestran su medidor (aunque sea 0: runa fuera de
## alcance = dato útil). Modificadores y runas que no pelearon, no: el daño
## que potencian se suma a la ACTIVA.
func _get_danio_a_mostrar(runa: RunaInstancia) -> float:
	if runa == null or not runa.es_activa():
		return -1.0
	if not _estado.danio_por_runa.has(runa) and not _runas_de_la_oleada.has(runa):
		return -1.0
	return _estado.get_danio_runa(runa)


func _get_porcentaje_danio(runa: RunaInstancia, total: float) -> float:
	if runa == null or total <= 0.0:
		return 0.0
	return _estado.get_danio_runa(runa) / total


# --- Render ----------------------------------------------------------------

func _refrescar() -> void:
	if _estado == null or not visible:
		return

	_esencia_label.text = "Esencia: %d" % _estado.esencia
	var hay_espacio: bool = _estado.indice_reserva_libre() != -1

	for i: int in _tarjetas.size():
		var plantilla: RunaData = _ofertas[i] if i < _ofertas.size() else null
		if plantilla == null:
			_tarjetas[i].mostrar_comprada()
			continue
		var precio: int = get_precio_oferta(i)
		var destino: Vector2i = _buscar_destino_fusion(plantilla)
		# Nivel al que llegaría tu runa (0 = no hay fusión): decide el badge.
		var nivel_fusion: int = 0
		if destino != SIN_UBICACION:
			nivel_fusion = _obtener_en(destino).nivel + 1
		_tarjetas[i].mostrar(plantilla, _estado.puede_pagar(precio),
				hay_espacio or nivel_fusion > 0, precio, _en_oferta[i], nivel_fusion)

	var danio_total: float = _estado.get_danio_total()
	for i: int in _ranuras_anillo.size():
		var runa: RunaInstancia = _gestor_runas.get_runa(i)
		_ranuras_anillo[i].mostrar(runa, _describir_ranura_anillo(i),
				_esta_seleccionada(Origen.ANILLO, i), _get_danio_a_mostrar(runa),
				_get_porcentaje_danio(runa, danio_total))
	for i: int in _ranuras_reserva.size():
		var runa: RunaInstancia = _estado.get_runa_reserva(i)
		_ranuras_reserva[i].mostrar(runa, "", _esta_seleccionada(Origen.RESERVA, i),
				_get_danio_a_mostrar(runa), _get_porcentaje_danio(runa, danio_total))

	_boton_reroll.text = "Reroll (%d)" % _costo_reroll
	_boton_reroll.disabled = not _estado.puede_pagar(_costo_reroll)

	var seleccionada: RunaInstancia = _obtener(_sel_origen, _sel_indice)
	_boton_vender.disabled = seleccionada == null
	_boton_vender.text = "Vender" if seleccionada == null \
			else "Vender (+%d)" % get_precio_venta(seleccionada)

	if seleccionada != null:
		_info.text = "«%s» seleccionada: hacé clic en otra ranura para moverla o intercambiarla." \
				% seleccionada.get_nombre()
	else:
		_info.text = "Clic en una runa para seleccionarla. Un MODIFICADOR potencia a la runa " \
				+ "ACTIVA a su izquierda. Comprar una runa que ya tenés la FUSIONA: " \
				+ "sube de nivel (Bronce → Plata → Oro)."

	_reproducir_destellos()
