class_name SelectorReliquias
extends CanvasLayer
## Panel post-Jefe: elegí 1 de 3 Reliquias gratis antes de la tienda.
## Sortea entre `reliquias_disponibles` excluyendo las que ya tenés.

signal reliquia_elegida(reliquia: ReliquiaData)

@export var reliquias_disponibles: Array[ReliquiaData] = []
@export var cantidad_opciones: int = 3

@onready var _tarjetas: HBoxContainer = %Tarjetas


func _ready() -> void:
	hide()


## Devuelve false si no queda ninguna reliquia por ofrecer (no se abre).
func abrir(ya_obtenidas: Array[ReliquiaData]) -> bool:
	var candidatas: Array = reliquias_no_obtenidas(ya_obtenidas)
	if candidatas.is_empty():
		return false
	candidatas.shuffle()

	UIUtil.limpiar(_tarjetas)
	for i: int in mini(cantidad_opciones, candidatas.size()):
		_tarjetas.add_child(_crear_tarjeta(candidatas[i] as ReliquiaData))
	show()
	return true


func cerrar() -> void:
	hide()


func reliquias_no_obtenidas(ya_obtenidas: Array[ReliquiaData]) -> Array:
	return reliquias_disponibles.filter(
			func(reliquia: ReliquiaData) -> bool: return not reliquia in ya_obtenidas)


func _crear_tarjeta(reliquia: ReliquiaData) -> Control:
	var partes: Array = UIUtil.crear_tarjeta(300.0)
	var panel: PanelContainer = partes[0]
	var contenido: VBoxContainer = partes[1]
	panel.custom_minimum_size.y = 220.0

	contenido.add_child(UIUtil.crear_label(reliquia.nombre, 22, reliquia.color))
	var descripcion := UIUtil.crear_label(reliquia.descripcion, 16, Color(0.9, 0.9, 0.95), true)
	descripcion.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenido.add_child(descripcion)

	var boton := Button.new()
	boton.text = "Elegir"
	boton.custom_minimum_size = Vector2(0.0, 44.0)
	boton.pressed.connect(reliquia_elegida.emit.bind(reliquia))
	contenido.add_child(boton)
	return panel
