class_name SantuarioArcano
extends VBoxContainer
## Árbol de mejoras permanentes. Cada compra descuenta Fragmentos Arcanos y
## SaveManager guarda automáticamente.

signal volver_presionado

@onready var _filas: VBoxContainer = $Desplazamiento/Filas
@onready var _boton_volver: Button = $BotonVolver


func _ready() -> void:
	_boton_volver.pressed.connect(volver_presionado.emit)
	SaveManager.datos_cambiados.connect(refrescar, CONNECT_DEFERRED) # Reconstruye después del clic.
	refrescar()


func refrescar() -> void:
	UIUtil.limpiar(_filas)
	for mejora: MejoraPermanenteData in SaveManager.CATALOGO.mejoras:
		_filas.add_child(_crear_fila(mejora))


func _crear_fila(mejora: MejoraPermanenteData) -> Control:
	var partes: Array = UIUtil.crear_tarjeta(0.0)
	var panel: PanelContainer = partes[0]
	var contenido: VBoxContainer = partes[1]
	var nivel: int = SaveManager.get_nivel_mejora(mejora.id)
	var costo: int = SaveManager.get_costo_siguiente_nivel(mejora.id)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override(&"separation", 16)
	contenido.add_child(fila)

	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.add_child(UIUtil.crear_label("%s   %s" % [mejora.nombre, mejora.describir_nivel(nivel)],
			19, Color(0.8, 0.65, 1.0)))
	textos.add_child(UIUtil.crear_label(mejora.descripcion, 14, Color(0.8, 0.8, 0.88), true))
	fila.add_child(textos)

	var efecto: String = "Actual: %s" % mejora.describir_valor(nivel)
	if costo >= 0:
		efecto += "  →  %s" % mejora.describir_valor(nivel + 1)
	var label_efecto := UIUtil.crear_label(efecto, 15, Color(0.75, 0.95, 0.8))
	label_efecto.custom_minimum_size = Vector2(240.0, 0.0)
	label_efecto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fila.add_child(label_efecto)

	var boton := Button.new()
	boton.custom_minimum_size = Vector2(200.0, 44.0)
	boton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if costo < 0:
		boton.text = "Nivel máximo"
		boton.disabled = true
	else:
		boton.text = "Mejorar (%d)" % costo
		boton.disabled = SaveManager.fragmentos_arcanos < costo
		boton.pressed.connect(SaveManager.comprar_mejora.bind(mejora.id))
	fila.add_child(boton)
	return panel
