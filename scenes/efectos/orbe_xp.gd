class_name OrbeXP
extends Node2D
## Destello de XP: nace donde murió el enemigo, se abre un poco hacia afuera
## durante `retraso` (0.2 s) y después vuela en curva (Bézier cuadrática)
## hacia el Núcleo. Al llegar entrega su XP con NivelManager.absorber_orbe(),
## que también hace sonar el "tic" con tono según lo llena que esté la barra.

const COLOR_CIAN: Color = Color(0.45, 0.95, 1.0)
const COLOR_DORADO: Color = Color(1.0, 0.8, 0.3)

var _nivel: NivelManager
var _destino: Node2D
var _cantidad: float = 0.0
var _color: Color = COLOR_CIAN
var _retraso: float = 0.2
var _duracion_vuelo: float = 0.5
var _tiempo: float = 0.0
var _inicio: Vector2
var _salida: Vector2
var _control: Vector2
var _radio: float = 3.0


func configurar(origen: Vector2, destino: Node2D, nivel: NivelManager, cantidad: float,
		color: Color, retraso: float = 0.2) -> void:
	global_position = origen
	_inicio = origen
	_destino = destino
	_nivel = nivel
	_cantidad = cantidad
	_color = color
	_retraso = retraso
	_radio = clampf(2.5 + cantidad * 0.15, 2.5, 5.0)
	# Pequeño estallido hacia afuera antes de ser atraído.
	_salida = origen + Vector2.from_angle(randf() * TAU) * randf_range(14.0, 30.0)
	_duracion_vuelo = randf_range(0.4, 0.6)
	z_index = 5


func _process(delta: float) -> void:
	_tiempo += delta
	if not is_instance_valid(_destino):
		queue_free()
		return
	if _tiempo < _retraso:
		var t_salida: float = ease(_tiempo / _retraso, 0.3) # Sale rápido y frena.
		global_position = _inicio.lerp(_salida, t_salida)
		if _control == Vector2.ZERO:
			_elegir_control()
	else:
		var t: float = clampf((_tiempo - _retraso) / _duracion_vuelo, 0.0, 1.0)
		t = t * t # Acelera al acercarse: "se lo traga" el Núcleo.
		var fin: Vector2 = _destino.global_position
		# Bézier cuadrática: salida -> control -> Núcleo.
		global_position = _salida.lerp(_control, t).lerp(_control.lerp(fin, t), t)
		if t >= 1.0:
			if _nivel != null:
				_nivel.absorber_orbe(_cantidad)
			queue_free()
			return
	queue_redraw()


## Punto de control a un costado del trayecto: la curva no es una recta.
func _elegir_control() -> void:
	var fin: Vector2 = _destino.global_position
	var medio: Vector2 = _salida.lerp(fin, 0.5)
	var lateral: Vector2 = (fin - _salida).orthogonal().normalized()
	_control = medio + lateral * randf_range(-90.0, 90.0)


func _draw() -> void:
	var latido: float = 0.85 + 0.15 * sin(_tiempo * 30.0)
	draw_circle(Vector2.ZERO, _radio * 2.2, Color(_color.r, _color.g, _color.b, 0.18))
	draw_circle(Vector2.ZERO, _radio * latido,
			Color(_color.r * 2.4, _color.g * 2.4, _color.b * 2.4))
	draw_circle(Vector2.ZERO, _radio * 0.45, Color(2.5, 2.5, 2.5))
