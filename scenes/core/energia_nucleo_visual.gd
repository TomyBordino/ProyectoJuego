class_name EnergiaNucleoVisual
extends ColorRect
## Visual del Núcleo con energia_nucleo.gdshader. Hijo de Core.
## - Integra la fase de la animación (velocidad variable sin saltos).
## - Pulso de Sobrecarga: `factor_sobrecarga` sube a 1 en `tiempo_subida`,
##   se sostiene mientras dura la aceleración y baja en `tiempo_bajada`.
## - Se apaga con la vida del Núcleo y destella al recibir golpes.

@export var pulso: PulsoSobrecarga
## Tamaño del rect respecto del radio del Núcleo (deja lugar para ondas y anillo).
@export var escala_tamano: float = 1.9
@export var velocidad_flujo: float = 0.6
## Velocidad del flujo con factor_sobrecarga = 1 (x veces la normal).
@export var multiplicador_sobrecarga: float = 3.5
@export var tiempo_subida: float = 0.12
@export var tiempo_bajada: float = 0.6
@export var duracion_destello: float = 0.12

var factor_sobrecarga: float = 0.0:
	set(valor):
		factor_sobrecarga = valor
		if _material != null:
			_material.set_shader_parameter(&"factor_sobrecarga", valor)
var destello: float = 0.0:
	set(valor):
		destello = valor
		if _material != null:
			_material.set_shader_parameter(&"destello", valor)

var _material: ShaderMaterial
var _fase: float = 0.0
var _tween_sobrecarga: Tween
var _tween_destello: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = (material as ShaderMaterial).duplicate() as ShaderMaterial
	material = _material
	var core := get_parent() as Core
	if core != null:
		var lado: float = core.radius * 2.0 * escala_tamano
		size = Vector2(lado, lado)
		position = -size * 0.5
		_material.set_shader_parameter(&"radio_cristal", 1.0 / escala_tamano)
		set_color_primario(core.color)
		core.health_changed.connect(_on_vida_cambiada)
		core.danado.connect(_on_danado)
	if pulso != null:
		pulso.activado.connect(_on_pulso_activado)


func _process(delta: float) -> void:
	_fase += delta * velocidad_flujo * lerpf(1.0, multiplicador_sobrecarga, factor_sobrecarga)
	_material.set_shader_parameter(&"fase", _fase)


func set_color_primario(color_nuevo: Color) -> void:
	_material.set_shader_parameter(&"color_primario", color_nuevo)


func _on_pulso_activado(_direccion: Vector2) -> void:
	if _tween_sobrecarga != null and _tween_sobrecarga.is_valid():
		_tween_sobrecarga.kill()
	var sostener: float = maxf(pulso.duracion_aceleracion - tiempo_subida - tiempo_bajada, 0.0)
	_tween_sobrecarga = create_tween()
	_tween_sobrecarga.tween_property(self, ^"factor_sobrecarga", 1.0, tiempo_subida) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween_sobrecarga.tween_interval(sostener)
	_tween_sobrecarga.tween_property(self, ^"factor_sobrecarga", 0.0, tiempo_bajada) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_vida_cambiada(actual: int, maxima: int) -> void:
	_material.set_shader_parameter(&"vida", float(actual) / float(maxi(maxima, 1)))


func _on_danado(_cantidad: int) -> void:
	if _tween_destello != null and _tween_destello.is_valid():
		_tween_destello.kill()
	destello = 1.0
	_tween_destello = create_tween()
	_tween_destello.tween_property(self, ^"destello", 0.0, duracion_destello)
