class_name FlashComponent
extends Node
## Hace parpadear en blanco a su padre (CanvasItem con un ShaderMaterial que
## use flash.gdshader). El material debe ser "Local to Scene" para que cada
## instancia parpadee por separado.

@export var duracion: float = 0.08

var _tween: Tween


func destellar() -> void:
	var lienzo := get_parent() as CanvasItem
	if lienzo == null:
		return
	var material := lienzo.material as ShaderMaterial
	if material == null:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	material.set_shader_parameter(&"flash", 1.0)
	_tween = create_tween()
	_tween.tween_interval(duracion)
	_tween.tween_callback(material.set_shader_parameter.bind(&"flash", 0.0))
