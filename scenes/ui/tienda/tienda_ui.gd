class_name TiendaUI
extends CanvasLayer
## Tienda entre oleadas.
##
## - 4 ofertas (ItemTienda) que mezclan RUNAS, MEJORAS del Núcleo (con
##   rareza Común/Rara/Épica según la Suerte), GLIFOS de habilidad y, si
##   tenés menos de 8 ranuras, a veces una RANURA adicional.
## - Candado por tarjeta: las bloqueadas conservan su ítem al hacer reroll y
##   en la tienda de la próxima oleada (comprarla la desbloquea).
## - Glifos: al comprarlo se entra en `seleccionando_objetivo_glifo`; las
##   runas ACTIVAS equipadas que pueden recibirlo se resaltan y al hacer
##   clic en una se graba sobre esa RunaInstancia (recién ahí se cobra).
##   Clic derecho, Esc o "Cancelar" en la tarjeta cancelan sin costo.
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
signal glifo_aplicado(glifo: GlifoMejoraData, runa: RunaInstancia)

enum Origen { NINGUNO, ANILLO, RESERVA }

const ESCENA_TARJETA: PackedScene = preload("res://scenes/ui/tienda/tarjeta_runa.tscn")
## Una ubicación es Vector2i(Origen, índice).
const SIN_UBICACION: Vector2i = Vector2i(-1, -1)

## Probabilidad de rareza (%) por tramo de oleadas:
##   [hasta_oleada, Común, Rara, Épica]. Más allá de 20 usa la última fila.
const TABLA_RAREZA: Array = [
	[3, 80.0, 18.0, 2.0],
	[7, 65.0, 28.0, 7.0],
	[12, 50.0, 35.0, 15.0],
	[20, 35.0, 40.0, 25.0],
]
## Inflación: precio_final = precio_base * (1.0 + oleada * 0.04).
const INFLACION_POR_OLEADA: float = 0.04
## Con suerte 1.0 se traslada la mitad del % de Común a Rara (60%) y Épica (40%).
const TRASLADO_POR_SUERTE: float = 0.5

@export var runas_disponibles: Array[RunaData] = []
@export var mejoras_disponibles: Array[MejoraNucleoData] = []
@export var glifos_disponibles: Array[GlifoMejoraData] = []
@export var cantidad_ofertas: int = 4

@export_group("Mezcla de ofertas")
## Pesos relativos de cada tipo al generar una tarjeta.
@export var peso_runa: float = 55.0
@export var peso_mejora: float = 25.0
@export var peso_glifo: float = 20.0
## Probabilidad (por visita/reroll) de que UNA tarjeta sea una ranura extra.
@export_range(0.0, 1.0, 0.05) var probabilidad_ranura: float = 0.2
@export_group("")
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

## true mientras se espera que el jugador elija una runa para el glifo.
var seleccionando_objetivo_glifo: bool = false

var _estado: EstadoPartida
var _gestor_runas: GestorDeRunas
var _stats_nucleo: NucleoStats
var _ofertas: Array[ItemTienda] = [] ## null = ya comprada.
var _en_oferta: Array[bool] = []
var _bloqueadas: Array[bool] = []
## Tarjeta del glifo que se está aplicando (-1 = ninguna).
var _indice_glifo: int = -1
## Oleada recién superada: define rareza e inflación de precios.
var _oleada_actual: int = 1
var _costo_reroll: int = 0
var _sel_origen: Origen = Origen.NINGUNO
var _sel_indice: int = -1
var _tarjetas: Array[TarjetaRuna] = []
var _ranuras_anillo: Array[RanuraUI] = []
var _ranuras_reserva: Array[RanuraUI] = []
## Fusiones que esperan su animación tras el próximo refresco.
var _destellos_pendientes: Array[Vector2i] = []
var _sonido_fusion: AudioStreamPlayer
## Desglose de daño de la última oleada (ventana que se abre con un botón).
var panel_dps: PanelDPS
var _ventana_dps: PanelContainer
var _boton_dps: Button
## Maestría del Núcleo: 1 botón por rama (se gastan Puntos de Maestría).
var _nivel_manager: NivelManager
var _label_maestria: Label
var _botones_maestria: Dictionary = {} ## NivelManager.Rama -> Button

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
	_crear_ventana_dps()


## Botón "Desglose de daño" en el pie + ventana flotante a la derecha (no
## entra fija en 720 px junto a tarjetas, anillo y reserva).
func _crear_ventana_dps() -> void:
	_boton_dps = Button.new()
	_boton_dps.text = "Desglose de daño"
	_boton_dps.toggle_mode = true
	_boton_dps.custom_minimum_size = Vector2(180, 48)
	_boton_dps.toggled.connect(_on_boton_dps_toggled)
	_boton_vender.get_parent().add_child(_boton_dps)
	_boton_vender.get_parent().move_child(_boton_dps, _boton_vender.get_index() + 1)

	_ventana_dps = PanelContainer.new()
	_ventana_dps.anchor_left = 1.0
	_ventana_dps.anchor_right = 1.0
	_ventana_dps.offset_left = -460.0
	_ventana_dps.offset_right = -24.0
	_ventana_dps.offset_top = 64.0
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.06, 0.06, 0.11, 0.97)
	estilo.border_color = Color(1.0, 1.0, 1.0, 0.25)
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(6)
	estilo.set_content_margin_all(12.0)
	_ventana_dps.add_theme_stylebox_override(&"panel", estilo)
	panel_dps = PanelDPS.new()
	_ventana_dps.add_child(panel_dps)
	_ventana_dps.hide()
	add_child(_ventana_dps)


func _on_boton_dps_toggled(activo: bool) -> void:
	_ventana_dps.visible = activo
	_refrescar_dps()


func _refrescar_dps() -> void:
	if _ventana_dps == null or not _ventana_dps.visible:
		return
	panel_dps.actualizar_desglose(_gestor_runas.obtener_reporte_dps(_estado.reserva),
			_gestor_runas.tiempo_combate_ronda)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not seleccionando_objetivo_glifo:
		return
	var clic_derecho := event as InputEventMouseButton
	if event.is_action_pressed(&"ui_cancel") \
			or (clic_derecho != null and clic_derecho.pressed
				and clic_derecho.button_index == MOUSE_BUTTON_RIGHT):
		_cancelar_glifo()
		get_viewport().set_input_as_handled()


## Llamar una vez desde Main antes de abrir la tienda.
func configurar(estado: EstadoPartida, gestor_runas: GestorDeRunas,
		stats_nucleo: NucleoStats) -> void:
	_estado = estado
	_gestor_runas = gestor_runas
	_stats_nucleo = stats_nucleo
	_stats_nucleo.cambiadas.connect(_refrescar)
	_estado.esencia_cambiada.connect(func(_esencia: int) -> void: _refrescar())
	_gestor_runas.runa_fusionada.connect(_on_runa_fusionada.bind(Origen.ANILLO))
	_estado.runa_fusionada.connect(_on_runa_fusionada.bind(Origen.RESERVA))

	for i: int in cantidad_ofertas:
		var tarjeta := ESCENA_TARJETA.instantiate() as TarjetaRuna
		_contenedor_tarjetas.add_child(tarjeta)
		tarjeta.comprar_presionado.connect(_on_comprar_presionado.bind(i))
		tarjeta.bloqueo_cambiado.connect(_on_bloqueo_cambiado.bind(i))
		_tarjetas.append(tarjeta)
	_ofertas.resize(cantidad_ofertas)
	_en_oferta.resize(cantidad_ofertas)
	_bloqueadas.resize(cantidad_ofertas)
	_en_oferta.fill(false)
	_bloqueadas.fill(false)

	_ranuras_anillo = _crear_ranuras(_contenedor_anillo, _gestor_runas.cantidad_ranuras, Origen.ANILLO)
	_ranuras_reserva = _crear_ranuras(_contenedor_reserva, _estado.tamanio_reserva, Origen.RESERVA)


## Fila "Maestría" bajo la cabecera: las 4 ramas incrementales sin tope.
## Llamar una vez desde Main (después de configurar()).
func configurar_maestria(nivel_manager: NivelManager) -> void:
	_nivel_manager = nivel_manager
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override(&"separation", 8)
	var cabecera: Control = _titulo.get_parent()
	cabecera.get_parent().add_child(fila)
	cabecera.get_parent().move_child(fila, cabecera.get_index() + 1)

	_label_maestria = Label.new()
	_label_maestria.custom_minimum_size = Vector2(150.0, 0.0)
	_label_maestria.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_maestria.add_theme_font_size_override(&"font_size", 15)
	_label_maestria.add_theme_color_override(&"font_color", Color(1.0, 0.82, 0.35))
	fila.add_child(_label_maestria)
	for rama: NivelManager.Rama in NivelManager.Rama.values():
		var boton := Button.new()
		boton.custom_minimum_size = Vector2(205.0, 42.0)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.add_theme_font_size_override(&"font_size", 12)
		boton.add_theme_color_override(&"font_color", NivelManager.color_rama(rama))
		boton.focus_mode = Control.FOCUS_NONE
		boton.pressed.connect(_on_maestria_presionada.bind(rama))
		fila.add_child(boton)
		_botones_maestria[rama] = boton
	nivel_manager.puntos_cambiados.connect(_refrescar_maestria.unbind(1))
	_refrescar_maestria()


func _on_maestria_presionada(rama: NivelManager.Rama) -> void:
	if _nivel_manager.comprar_rama(rama):
		NivelRunaUI.destellar(_botones_maestria[rama])
		_refrescar() # Las stats cambiaron: precios/DPS/descripciones al día.


func _refrescar_maestria() -> void:
	if _nivel_manager == null:
		return
	var puntos: int = _nivel_manager.puntos_maestria
	_label_maestria.text = "Maestría Nv.%d\n%d punto%s" % [_nivel_manager.nivel_actual, puntos,
			"" if puntos == 1 else "s"]
	for rama: NivelManager.Rama in _botones_maestria:
		var boton: Button = _botones_maestria[rama]
		boton.text = "%s  Nv.%d\n%s" % [NivelManager.nombre_rama(rama),
				_nivel_manager.get_nivel_rama(rama), _nivel_manager.describir_rama(rama)]
		boton.disabled = puntos <= 0


func abrir(oleada_superada: int) -> void:
	_titulo.text = "Oleada %d superada" % oleada_superada
	_oleada_actual = maxi(oleada_superada, 1)
	_costo_reroll = costo_reroll_inicial
	_deseleccionar()
	_generar_ofertas()
	_refrescar_maestria()
	show()
	_resolver_fusiones() # Por si el kit inicial ya trae copias repetidas.
	_refrescar()


func cerrar() -> void:
	_cancelar_glifo()
	_boton_dps.button_pressed = false # También oculta la ventana.
	_deseleccionar()
	hide()


## Una runa fusionada vale lo que las copias que la formaron.
func get_precio_venta(runa: RunaInstancia) -> int:
	return floori(runa.data.costo * runa.copias * porcentaje_venta)


# --- Ofertas ---------------------------------------------------------------

## Regenera las tarjetas NO bloqueadas (las bloqueadas conservan su ítem).
func _generar_ofertas() -> void:
	var hay_ranura: bool = false
	var ids_en_venta: Array[String] = []
	for i: int in cantidad_ofertas:
		if _esta_conservada(i):
			if _ofertas[i].tipo == ItemTienda.TipoItemTienda.DESBLOQUEAR_RANURA:
				hay_ranura = true
			elif _ofertas[i].tipo == ItemTienda.TipoItemTienda.RUNA:
				ids_en_venta.append(_ofertas[i].runa.get_id())

	# A lo sumo una ranura por tienda, en una tarjeta libre al azar.
	var indice_ranura: int = -1
	if not hay_ranura and _stats_nucleo.puede_desbloquear_ranura() \
			and randf() < probabilidad_ranura:
		var libres: Array[int] = []
		for i: int in cantidad_ofertas:
			if not _esta_conservada(i):
				libres.append(i)
		if not libres.is_empty():
			indice_ranura = libres.pick_random()

	for i: int in cantidad_ofertas:
		if _esta_conservada(i):
			continue
		_bloqueadas[i] = false
		if i == indice_ranura:
			_ofertas[i] = ItemTienda.de_ranura(_stats_nucleo.ranuras_desbloqueadas)
		else:
			_ofertas[i] = _generar_item(ids_en_venta)
		_en_oferta[i] = randf() < probabilidad_oferta


## Una tarjeta se conserva si está bloqueada y todavía tiene ítem.
func _esta_conservada(indice: int) -> bool:
	return _bloqueadas[indice] and _ofertas[indice] != null


## Tipo al azar según los pesos; si su catálogo está vacío, cae en runa.
func _generar_item(ids_en_venta: Array[String]) -> ItemTienda:
	var total: float = peso_runa + peso_mejora + peso_glifo
	var tirada: float = randf() * total
	if tirada >= peso_runa and tirada < peso_runa + peso_mejora \
			and not mejoras_disponibles.is_empty():
		return ItemTienda.de_mejora(mejoras_disponibles.pick_random(),
				sortear_rareza_segun_oleada(_oleada_actual, _stats_nucleo.suerte) as ItemTienda.Rareza)
	if tirada >= peso_runa + peso_mejora and not glifos_disponibles.is_empty():
		return ItemTienda.de_glifo(glifos_disponibles.pick_random())
	# Runa sin repetir las que ya están en venta (mientras alcance el catálogo).
	var candidatas: Array[RunaData] = []
	candidatas.assign(runas_disponibles.filter(
			func(r: RunaData) -> bool: return not ids_en_venta.has(r.get_id())))
	if candidatas.is_empty():
		candidatas = runas_disponibles
	if candidatas.is_empty():
		push_warning("TiendaUI: no hay runas en 'runas_disponibles'.")
		return ItemTienda.de_mejora(mejoras_disponibles.pick_random(), ItemTienda.Rareza.COMUN)
	var runa: RunaData = candidatas.pick_random()
	ids_en_venta.append(runa.get_id())
	return ItemTienda.de_runa(runa)


## Sorteo ponderado de rareza (devuelve ItemTienda.Rareza como int) según
## la tabla de oleadas. La suerte traslada probabilidad de Común a Rara/Épica.
func sortear_rareza_segun_oleada(oleada: int, suerte: float) -> int:
	var fila: Array = TABLA_RAREZA[TABLA_RAREZA.size() - 1]
	for tramo: Array in TABLA_RAREZA:
		if oleada <= int(tramo[0]):
			fila = tramo
			break
	var comun: float = fila[1]
	var rara: float = fila[2]
	var epica: float = fila[3]
	var traslado: float = comun * clampf(suerte * TRASLADO_POR_SUERTE, 0.0, 0.9)
	comun -= traslado
	rara += traslado * 0.6
	epica += traslado * 0.4

	var tirada: float = randf() * (comun + rara + epica)
	if tirada < epica:
		return ItemTienda.Rareza.EPICA
	if tirada < epica + rara:
		return ItemTienda.Rareza.RARA
	return ItemTienda.Rareza.COMUN


## Precio con rareza (ya incluida en get_costo) e inflación por oleada,
## antes de descuentos.
func get_precio_base(indice: int) -> int:
	var item: ItemTienda = _ofertas[indice]
	if item == null:
		return 0
	return roundi(item.get_costo() * (1.0 + _oleada_actual * INFLACION_POR_OLEADA))


func get_precio_oferta(indice: int) -> int:
	var precio: int = get_precio_base(indice)
	return roundi(precio * (1.0 - descuento_oferta)) if _en_oferta[indice] else precio


func _on_bloqueo_cambiado(bloqueada: bool, indice: int) -> void:
	_bloqueadas[indice] = bloqueada


func _on_comprar_presionado(indice: int) -> void:
	var item: ItemTienda = _ofertas[indice]
	if item == null:
		return
	if seleccionando_objetivo_glifo:
		if indice == _indice_glifo:
			_cancelar_glifo() # El botón de esa tarjeta dice "Cancelar".
			_refrescar()
		return
	var precio: int = get_precio_oferta(indice)
	if not _estado.puede_pagar(precio):
		return

	match item.tipo:
		ItemTienda.TipoItemTienda.RUNA:
			_comprar_runa(indice, item.runa, precio)
		ItemTienda.TipoItemTienda.MEJORA_NUCLEO:
			_estado.gastar_esencia(precio)
			_stats_nucleo.aplicar_bono(item.mejora.estadistica, item.mejora.get_valor(item.rareza))
			_marcar_comprada(indice)
		ItemTienda.TipoItemTienda.GLIFO_HABILIDAD:
			_iniciar_glifo(indice) # Se cobra al elegir la runa.
		ItemTienda.TipoItemTienda.DESBLOQUEAR_RANURA:
			if _stats_nucleo.puede_desbloquear_ranura():
				_estado.gastar_esencia(precio)
				_stats_nucleo.desbloquear_ranura() # Core agranda el anillo.
				_marcar_comprada(indice)
	_refrescar()


func _comprar_runa(indice: int, plantilla: RunaData, precio: int) -> void:
	var destino: Vector2i = _buscar_destino_fusion(plantilla)
	var libre: int = _estado.indice_reserva_libre()
	if destino == SIN_UBICACION and libre == -1:
		return # Sin lugar y sin fusión posible.
	if not _estado.gastar_esencia(precio):
		return
	_marcar_comprada(indice)
	if destino != SIN_UBICACION:
		_fusionar_en(destino, 1) # La copia se absorbe: no ocupa lugar.
	else:
		_estado.set_runa_reserva(libre, RunaInstancia.crear(plantilla))
	_resolver_fusiones()


## Una tarjeta comprada queda vacía y se desbloquea.
func _marcar_comprada(indice: int) -> void:
	_ofertas[indice] = null
	_bloqueadas[indice] = false
	_tarjetas[indice].set_bloqueada(false)


func _on_reroll_presionado() -> void:
	if seleccionando_objetivo_glifo or not _estado.gastar_esencia(_costo_reroll):
		return
	_costo_reroll += incremento_costo_reroll
	_generar_ofertas()
	_refrescar()


# --- Glifos ------------------------------------------------------------------

func _hay_objetivo_glifo() -> bool:
	for i: int in _gestor_runas.cantidad_ranuras:
		if _es_objetivo_glifo(i):
			return true
	return false


func _es_objetivo_glifo(ranura: int) -> bool:
	var runa: RunaInstancia = _gestor_runas.get_runa(ranura)
	return runa != null and runa.puede_recibir_glifo()


func _iniciar_glifo(indice: int) -> void:
	if not _hay_objetivo_glifo():
		return
	_deseleccionar()
	seleccionando_objetivo_glifo = true
	_indice_glifo = indice


func _cancelar_glifo() -> void:
	seleccionando_objetivo_glifo = false
	_indice_glifo = -1


## Clic en una ranura del anillo durante la selección de glifo.
func _aplicar_glifo_en(ranura: int) -> void:
	if not _es_objetivo_glifo(ranura):
		return
	var item: ItemTienda = _ofertas[_indice_glifo]
	var precio: int = get_precio_oferta(_indice_glifo)
	if item == null or not _estado.gastar_esencia(precio):
		_cancelar_glifo()
		return
	var runa: RunaInstancia = _gestor_runas.get_runa(ranura)
	runa.agregar_glifo(item.glifo)
	_gestor_runas.refrescar_estadisticas()
	_marcar_comprada(_indice_glifo)
	_cancelar_glifo()
	glifo_aplicado.emit(item.glifo, runa)
	_refrescar()
	if ranura < _ranuras_anillo.size():
		_ranuras_anillo[ranura].destellar()
		NivelRunaUI.mostrar_texto_flotante(self, _ranuras_anillo[ranura],
				"¡%s!" % item.glifo.nombre, item.glifo.color)
		_sonido_fusion.pitch_scale = 1.5
		_sonido_fusion.play()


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
				runa_a.heredar_glifos(runa_b)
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

## El anillo puede crecer (Ranura Adicional): rehace sus botones si cambió.
func _sincronizar_ranuras_anillo() -> void:
	if _ranuras_anillo.size() == _gestor_runas.cantidad_ranuras:
		return
	UIUtil.limpiar(_contenedor_anillo)
	_ranuras_anillo = _crear_ranuras(_contenedor_anillo, _gestor_runas.cantidad_ranuras,
			Origen.ANILLO)


func _crear_ranuras(contenedor: HBoxContainer, cantidad: int, origen: Origen) -> Array[RanuraUI]:
	var creadas: Array[RanuraUI] = []
	for i: int in cantidad:
		var ranura := RanuraUI.new()
		ranura.pressed.connect(_on_ranura_presionada.bind(origen, i))
		contenedor.add_child(ranura)
		creadas.append(ranura)
	return creadas


func _on_ranura_presionada(origen: Origen, indice: int) -> void:
	if seleccionando_objetivo_glifo:
		if origen == Origen.ANILLO:
			_aplicar_glifo_en(indice)
		_refrescar() # Restaura el estado visual del botón presionado.
		return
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
	if seleccionando_objetivo_glifo:
		return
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

## Las ACTIVAS que pelearon muestran su medidor (aunque sea 0: runa fuera
## de alcance = dato útil). Modificadores y runas nuevas, no: el daño que
## potencian se suma a la ACTIVA.
func _get_danio_a_mostrar(runa: RunaInstancia) -> float:
	if runa == null or not runa.es_activa():
		return -1.0
	if not runa.participo_ronda and runa.danyo_ronda <= 0.0:
		return -1.0
	return runa.danyo_ronda


func _get_porcentaje_danio(runa: RunaInstancia, total: float) -> float:
	if runa == null or total <= 0.0:
		return 0.0
	return runa.danyo_ronda / total


## Daño de la oleada de todas tus runas (anillo + reserva).
func _get_danio_total_ronda() -> float:
	var total: float = 0.0
	for runa: RunaInstancia in _gestor_runas.get_runas_equipadas() + _estado.reserva:
		if runa != null:
			total += runa.danyo_ronda
	return total


# --- Render ----------------------------------------------------------------

func _refrescar() -> void:
	if _estado == null or not visible:
		return

	_sincronizar_ranuras_anillo()
	_esencia_label.text = "Esencia: %d" % _estado.esencia

	for i: int in _tarjetas.size():
		_refrescar_tarjeta(i)

	var danio_total: float = _get_danio_total_ronda()
	for i: int in _ranuras_anillo.size():
		var runa: RunaInstancia = _gestor_runas.get_runa(i)
		_ranuras_anillo[i].mostrar(runa, _describir_ranura_anillo(i),
				_esta_seleccionada(Origen.ANILLO, i), _get_danio_a_mostrar(runa),
				_get_porcentaje_danio(runa, danio_total))
		var modo: RanuraUI.ModoGlifo = RanuraUI.ModoGlifo.NINGUNO
		if seleccionando_objetivo_glifo:
			modo = RanuraUI.ModoGlifo.OBJETIVO_VALIDO if _es_objetivo_glifo(i) \
					else RanuraUI.ModoGlifo.NO_VALIDO
		_ranuras_anillo[i].set_modo_glifo(modo)
	for i: int in _ranuras_reserva.size():
		var runa: RunaInstancia = _estado.get_runa_reserva(i)
		_ranuras_reserva[i].mostrar(runa, "", _esta_seleccionada(Origen.RESERVA, i),
				_get_danio_a_mostrar(runa), _get_porcentaje_danio(runa, danio_total))
		_ranuras_reserva[i].set_modo_glifo(RanuraUI.ModoGlifo.NO_VALIDO
				if seleccionando_objetivo_glifo else RanuraUI.ModoGlifo.NINGUNO)

	_boton_reroll.text = "Reroll (%d)" % _costo_reroll
	_boton_reroll.disabled = seleccionando_objetivo_glifo or not _estado.puede_pagar(_costo_reroll)
	_boton_siguiente.disabled = seleccionando_objetivo_glifo

	var seleccionada: RunaInstancia = _obtener(_sel_origen, _sel_indice)
	_boton_vender.disabled = seleccionada == null or seleccionando_objetivo_glifo
	_boton_vender.text = "Vender" if seleccionada == null \
			else "Vender (+%d)" % get_precio_venta(seleccionada)

	if seleccionando_objetivo_glifo:
		_info.text = "Elegí una runa ACTIVA del anillo para grabar «%s» (máx. %d glifos por runa). " \
				% [_ofertas[_indice_glifo].get_nombre(), RunaInstancia.MAX_GLIFOS] \
				+ "Clic derecho o Esc para cancelar."
	elif seleccionada != null:
		_info.text = "«%s» seleccionada: hacé clic en otra ranura para moverla o intercambiarla." \
				% seleccionada.get_nombre()
	else:
		_info.text = "Clic en una runa para seleccionarla. Un MODIFICADOR potencia a la runa " \
				+ "ACTIVA a su izquierda. Comprar una runa que ya tenés la FUSIONA. " \
				+ "El candado conserva una oferta.\nNúcleo: " + _stats_nucleo.describir()

	_refrescar_dps()
	_reproducir_destellos()


## Texto, estado del botón y badge de cada tarjeta según su ítem.
func _refrescar_tarjeta(indice: int) -> void:
	var tarjeta: TarjetaRuna = _tarjetas[indice]
	var item: ItemTienda = _ofertas[indice]
	if item == null:
		tarjeta.mostrar_comprada()
		return
	tarjeta.set_bloqueada(_bloqueadas[indice])
	var precio: int = get_precio_oferta(indice)
	var puede_pagar: bool = _estado.puede_pagar(precio)
	var texto: String = "Comprar (%d)" % precio
	if _en_oferta[indice]:
		texto = "Comprar (%d, antes %d)" % [precio, get_precio_base(indice)]
	var habilitado: bool = puede_pagar and not seleccionando_objetivo_glifo
	var nivel_fusion: int = 0

	match item.tipo:
		ItemTienda.TipoItemTienda.RUNA:
			var destino: Vector2i = _buscar_destino_fusion(item.runa)
			if destino != SIN_UBICACION:
				nivel_fusion = _obtener_en(destino).nivel + 1
				texto = "Comprar y fusionar (%d)" % precio
			elif _estado.indice_reserva_libre() == -1:
				texto = "Reserva llena"
				habilitado = false
		ItemTienda.TipoItemTienda.GLIFO_HABILIDAD:
			if seleccionando_objetivo_glifo and indice == _indice_glifo:
				texto = "Cancelar"
				habilitado = true
			elif not _hay_objetivo_glifo():
				texto = "Sin runas válidas"
				habilitado = false
		ItemTienda.TipoItemTienda.DESBLOQUEAR_RANURA:
			if not _stats_nucleo.puede_desbloquear_ranura():
				texto = "Máximo alcanzado"
				habilitado = false
	tarjeta.mostrar(item, precio, texto, habilitado, _en_oferta[indice], nivel_fusion)
