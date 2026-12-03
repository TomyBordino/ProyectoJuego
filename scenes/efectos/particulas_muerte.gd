class_name ParticulasMuerte
extends CPUParticles2D
## Estallido one-shot de chispas del color del enemigo. Se libera solo.
## CPUParticles2D funciona igual en Forward+ y en Compatibility.

## Intensidad HDR para que las chispas brillen con el Glow.
@export var intensidad_brillo: float = 1.8

var _radio_origen: float = 14.0


func configurar(posicion: Vector2, color_base: Color, radio_origen: float) -> void:
	position = posicion
	_radio_origen = radio_origen
	color = Color(color_base.r * intensidad_brillo, color_base.g * intensidad_brillo,
			color_base.b * intensidad_brillo)


func _ready() -> void:
	# Enemigos más grandes = más chispas y más rápidas.
	amount = clampi(roundi(_radio_origen * 1.2), 6, 40)
	emission_sphere_radius = _radio_origen * 0.6
	initial_velocity_max *= clampf(_radio_origen / 14.0, 0.8, 1.8)
	emitting = true
	get_tree().create_timer(lifetime + 0.2, false).timeout.connect(queue_free)
