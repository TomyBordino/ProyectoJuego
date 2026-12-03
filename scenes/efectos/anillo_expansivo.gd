class_name AnilloExpansivo
extends Line2D
## Onda expansiva circular: un Line2D que crece desde `radio_inicial` hasta
## `radio_final`, se afina y se desvanece. Color HDR para el Glow.
## Uso:
##   var anillo := AnilloExpansivo.new()
##   Efectos.agregar(self, anillo)
##   anillo.lanzar(global_position, 280.0, Color(1.0, 0.75, 0.25))

const SEGMENTOS: int = 64

var radio: float = 0.0:
	set(valor):
		radio = valor
		_reconstruir()


func lanzar(origen: Vector2, radio_final: float, color: Color, duracion: float = 0.45,
		radio_inicial: float = 20.0, grosor: float = 10.0, intensidad_hdr: float = 2.5) -> void:
	global_position = origen
	closed = true
	joint_mode = Line2D.LINE_JOINT_ROUND
	width = grosor
	default_color = Color(color.r * intensidad_hdr, color.g * intensidad_hdr,
			color.b * intensidad_hdr, 1.0)
	radio = radio_inicial
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(self, ^"radio", radio_final, duracion) \
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, ^"width", 1.0, duracion).set_ease(Tween.EASE_IN)
	tween.tween_property(self, ^"modulate:a", 0.0, duracion) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)


func _reconstruir() -> void:
	var puntos := PackedVector2Array()
	puntos.resize(SEGMENTOS)
	for i: int in SEGMENTOS:
		puntos[i] = Vector2.from_angle(TAU * i / SEGMENTOS) * radio
	points = puntos
