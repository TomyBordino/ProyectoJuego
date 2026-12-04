class_name PanelSinergias
extends CanvasLayer
## Panel lateral izquierdo con las Sinergias Elementales. Visible en combate
## y en la tienda (capa por encima de la tienda). Escucha
## SinergiaManager.sinergias_actualizadas y muestra por elemento:
##   [■] Fuego: 2/4
##       (2) Quemadura +50% daño            <- iluminado si está activo
##       (4) Morir quemado provoca...        <- atenuado si falta
## Arcano 4 muestra además una barra con la carga de la próxima descarga.

const ALFA_INACTIVO: float = 0.35
const ANCHO: float = 200.0
## Margen desde el borde izquierdo (igual que el HUD).
const MARGEN_IZQUIERDO: float = 20.0

@export var manager: SinergiaManager

var _titulos: Dictionary = {} ## Elemento -> Label
var _tiers: Dictionary = {} ## Elemento -> Array[Label] (uno por umbral)
var _barra_arcana: ProgressBar


func _ready() -> void:
	layer = 12 # Sobre la tienda (10) y las reliquias (11).
	_construir()
	if manager != null:
		manager.sinergias_actualizadas.connect(_on_sinergias_actualizadas)
		manager.descarga_arcana_progreso.connect(_on_descarga_arcana)
		_on_sinergias_actualizadas(manager.conteos)


func _construir() -> void:
	var fondo := PanelContainer.new()
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo.anchor_top = 0.5
	fondo.anchor_bottom = 0.5
	fondo.offset_left = MARGEN_IZQUIERDO
	fondo.offset_right = MARGEN_IZQUIERDO + ANCHO
	fondo.offset_top = -170.0
	fondo.offset_bottom = 170.0
	# Si el contenido mide más de 340 px, crece parejo hacia arriba y abajo.
	fondo.grow_vertical = Control.GROW_DIRECTION_BOTH
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.05, 0.05, 0.1, 0.7)
	estilo.set_corner_radius_all(6)
	estilo.set_content_margin_all(8.0)
	fondo.add_theme_stylebox_override(&"panel", estilo)
	add_child(fondo)

	var lista := VBoxContainer.new()
	lista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lista.add_theme_constant_override(&"separation", 6)
	fondo.add_child(lista)
	lista.add_child(UIUtil.crear_label("Sinergias", 15, Color(0.85, 0.85, 0.95)))

	for elemento: RunaData.Elemento in SinergiaManager.ELEMENTOS:
		var color: Color = RunaData.color_de_elemento(elemento)
		var fila := HBoxContainer.new()
		fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icono := ColorRect.new() # Ícono placeholder: el color del elemento.
		icono.color = color
		icono.custom_minimum_size = Vector2(12, 12)
		icono.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fila.add_child(icono)
		var titulo := UIUtil.crear_label("", 14, color)
		fila.add_child(titulo)
		lista.add_child(fila)
		_titulos[elemento] = titulo

		var labels: Array[Label] = []
		for umbral: int in SinergiaManager.UMBRALES:
			var label := UIUtil.crear_label("(%d) %s" % [umbral,
					SinergiaManager.descripcion(elemento, umbral)], 11, Color.WHITE, true)
			label.custom_minimum_size = Vector2(ANCHO - 16.0, 0.0)
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lista.add_child(label)
			labels.append(label)
		_tiers[elemento] = labels

		if elemento == RunaData.Elemento.ARCANO:
			_barra_arcana = ProgressBar.new()
			_barra_arcana.custom_minimum_size = Vector2(0, 4)
			_barra_arcana.show_percentage = false
			_barra_arcana.max_value = 1.0
			_barra_arcana.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var relleno := StyleBoxFlat.new()
			relleno.bg_color = color
			_barra_arcana.add_theme_stylebox_override(&"fill", relleno)
			lista.add_child(_barra_arcana)


func _on_sinergias_actualizadas(conteos: Dictionary) -> void:
	for elemento: RunaData.Elemento in SinergiaManager.ELEMENTOS:
		var piezas: int = int(conteos.get(elemento, 0))
		var nombre: String = String(RunaData.Elemento.keys()[elemento]).capitalize()
		var titulo: Label = _titulos[elemento]
		titulo.text = "%s: %d/%d" % [nombre, piezas, SinergiaManager.PIEZAS_MAXIMAS]
		titulo.modulate.a = 1.0 if piezas > 0 else 0.55
		var labels: Array[Label] = _tiers[elemento]
		for i: int in labels.size():
			var activo: bool = piezas >= SinergiaManager.UMBRALES[i]
			# Iluminado (HDR suave) si está activo; atenuado si falta.
			labels[i].modulate = Color(1.25, 1.25, 1.25, 1.0) if activo \
					else Color(1.0, 1.0, 1.0, ALFA_INACTIVO)
	_barra_arcana.visible = int(conteos.get(RunaData.Elemento.ARCANO, 0)) >= 4


func _on_descarga_arcana(progreso: float) -> void:
	_barra_arcana.value = progreso
