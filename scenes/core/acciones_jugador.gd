class_name AccionesJugador
extends RefCounted
## Acciones de input del jugador en combate. Se registran por código (si no
## existen ya) para no depender de project.godot, que el editor suele
## reescribir. Si las definís en Proyecto → Configuración → Mapa de
## Entrada con el mismo nombre, se respetan las tuyas.

const PULSO_SOBRECARGA: StringName = &"pulso_sobrecarga"
const ENFOQUE_PRIORIDAD: StringName = &"enfoque_prioridad"


static func registrar() -> void:
	if not InputMap.has_action(PULSO_SOBRECARGA):
		InputMap.add_action(PULSO_SOBRECARGA)
		InputMap.action_add_event(PULSO_SOBRECARGA, _boton_mouse(MOUSE_BUTTON_LEFT))
		var espacio := InputEventKey.new()
		espacio.physical_keycode = KEY_SPACE
		InputMap.action_add_event(PULSO_SOBRECARGA, espacio)
	if not InputMap.has_action(ENFOQUE_PRIORIDAD):
		InputMap.add_action(ENFOQUE_PRIORIDAD)
		InputMap.action_add_event(ENFOQUE_PRIORIDAD, _boton_mouse(MOUSE_BUTTON_RIGHT))


static func _boton_mouse(boton: MouseButton) -> InputEventMouseButton:
	var evento := InputEventMouseButton.new()
	evento.button_index = boton
	return evento
