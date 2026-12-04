class_name EstelaLinea
extends Line2D
## Estela corta: guarda las últimas `cantidad_puntos` posiciones GLOBALES de
## su padre (top_level: no hereda su transform) y las une con un Line2D que
## se afina y se desvanece hacia la cola (Gradient de 0.0 a 1.0 de opacidad).
## Uso: crear con EstelaLinea.crear(color, ancho) y add_child al dueño;
## llamar registrar(global_position) en cada _physics_process.

@export var cantidad_puntos: int = 6


static func crear(color: Color, ancho: float, puntos: int = 6,
		intensidad_hdr: float = 1.6) -> EstelaLinea:
	var estela := EstelaLinea.new()
	estela.cantidad_puntos = puntos
	estela.width = ancho
	estela.top_level = true
	estela.show_behind_parent = true
	estela.joint_mode = Line2D.LINE_JOINT_ROUND
	estela.begin_cap_mode = Line2D.LINE_CAP_ROUND
	estela.end_cap_mode = Line2D.LINE_CAP_ROUND
	var brillo := Color(color.r * intensidad_hdr, color.g * intensidad_hdr,
			color.b * intensidad_hdr)
	# Los puntos van de la cola (más vieja) a la punta: 0.0 -> 1.0 de opacidad.
	var degradado := Gradient.new()
	degradado.set_color(0, Color(brillo, 0.0))
	degradado.set_color(1, Color(brillo, 1.0))
	estela.gradient = degradado
	var curva := Curve.new() # Fina en la cola, ancha en la punta.
	curva.add_point(Vector2(0.0, 0.2))
	curva.add_point(Vector2(1.0, 1.0))
	estela.width_curve = curva
	return estela


func registrar(posicion_global: Vector2) -> void:
	add_point(posicion_global)
	while get_point_count() > cantidad_puntos:
		remove_point(0)


func vaciar() -> void:
	clear_points()
