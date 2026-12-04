extends Control
## Menú principal: Jugar (elegir núcleo), Santuario Arcano y Salir.
## Solo cambia de panel y de escena; los datos los maneja SaveManager.

const ESCENA_PARTIDA: String = "res://scenes/main/main.tscn"

@onready var _info: Label = %Info
@onready var _panel_principal: Control = %PanelPrincipal
@onready var _selector: SelectorNucleos = %SelectorNucleos
@onready var _santuario: SantuarioArcano = %SantuarioArcano


func _ready() -> void:
	get_tree().paused = false
	%BotonJugar.pressed.connect(_mostrar.bind(_selector))
	%BotonSantuario.pressed.connect(_mostrar.bind(_santuario))
	%BotonSalir.pressed.connect(get_tree().quit)
	_selector.volver_presionado.connect(_mostrar.bind(_panel_principal))
	_selector.nucleo_elegido.connect(_on_nucleo_elegido)
	_santuario.volver_presionado.connect(_mostrar.bind(_panel_principal))
	SaveManager.datos_cambiados.connect(_refrescar_info)

	_refrescar_info()
	_mostrar(_panel_principal)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _panel_principal.visible:
		_mostrar(_panel_principal)


func _mostrar(panel: Control) -> void:
	for candidato: Control in [_panel_principal, _selector, _santuario]:
		candidato.visible = candidato == panel


func _refrescar_info() -> void:
	_info.text = "Cuenta Nv. %d (%d/%d XP)   ·   Fragmentos Arcanos: %d   ·   Mejor oleada: %d   ·   Partidas: %d" % [
		SaveManager.nivel_cuenta, floori(SaveManager.xp_cuenta),
		roundi(SaveManager.xp_para_nivel_cuenta(SaveManager.nivel_cuenta)),
		SaveManager.fragmentos_arcanos, SaveManager.mejor_oleada, SaveManager.partidas_jugadas]


func _on_nucleo_elegido(id: StringName) -> void:
	SaveManager.seleccionar_nucleo(id)
	get_tree().change_scene_to_file(ESCENA_PARTIDA)
