class_name SelectorNucleos
extends VBoxContainer
## Panel "Jugar": una tarjeta por núcleo del catálogo. Los desbloqueados se
## pueden jugar; los bloqueados muestran su costo en Fragmentos Arcanos.

signal volver_presionado
signal nucleo_elegido(id: StringName)

@onready var _tarjetas: HBoxContainer = $Tarjetas
@onready var _boton_volver: Button = $BotonVolver


func _ready() -> void:
	_boton_volver.pressed.connect(volver_presionado.emit)
	SaveManager.datos_cambiados.connect(refrescar, CONNECT_DEFERRED) # Reconstruye después del clic.
	refrescar()


func refrescar() -> void:
	UIUtil.limpiar(_tarjetas)
	for nucleo: NucleoData in SaveManager.CATALOGO.nucleos:
		_tarjetas.add_child(_crear_tarjeta(nucleo))


func _crear_tarjeta(nucleo: NucleoData) -> Control:
	var partes: Array = UIUtil.crear_tarjeta(280.0)
	var panel: PanelContainer = partes[0]
	var contenido: VBoxContainer = partes[1]
	var desbloqueado: bool = SaveManager.esta_desbloqueado(nucleo.id)

	contenido.add_child(UIUtil.crear_label(nucleo.nombre, 22, nucleo.color))
	contenido.add_child(UIUtil.crear_label(nucleo.descripcion, 15, Color(0.85, 0.85, 0.9), true))
	contenido.add_child(UIUtil.crear_label("Vida base: %d" % nucleo.vida_base, 15,
			Color(0.75, 0.9, 0.75)))
	contenido.add_child(UIUtil.crear_label(nucleo.describir_bonus(), 15, Color(1.0, 0.85, 0.5)))
	contenido.add_child(UIUtil.crear_label(_describir_runas(nucleo), 14,
			Color(0.65, 0.65, 0.75), true))

	var boton := Button.new()
	boton.custom_minimum_size = Vector2(0.0, 44.0)
	if desbloqueado:
		boton.text = "Jugar"
		if nucleo.id == SaveManager.nucleo_seleccionado:
			boton.text = "Jugar (último usado)"
		boton.pressed.connect(nucleo_elegido.emit.bind(nucleo.id))
	else:
		panel.modulate = Color(1.0, 1.0, 1.0, 0.75)
		boton.text = "Desbloquear (%d fragmentos)" % nucleo.costo_desbloqueo
		boton.disabled = SaveManager.fragmentos_arcanos < nucleo.costo_desbloqueo
		boton.pressed.connect(SaveManager.desbloquear_nucleo.bind(nucleo.id))
	contenido.add_child(boton)
	return panel


func _describir_runas(nucleo: NucleoData) -> String:
	var nombres: PackedStringArray = []
	for runa: RunaData in nucleo.runas_iniciales:
		if runa != null:
			nombres.append(runa.nombre)
	return "Runas iniciales: " + (", ".join(nombres) if not nombres.is_empty() else "ninguna")
