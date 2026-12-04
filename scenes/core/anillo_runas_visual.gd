class_name AnilloRunasVisual
extends Node2D
## Dibuja el anillo de ranuras alrededor del Núcleo (placeholder sin assets):
## - ACTIVA: color del elemento; se "llena" a medida que recarga.
## - MODIFICADOR: círculo claro con su inicial y una línea hacia la ACTIVA
##   que potencia. Si no potencia a ninguna se ve apagado.
## - Vacía: contorno tenue.
## - Nivel 2/3: aro de color Plata/Oro alrededor de la ranura.

@export var gestor: GestorDeRunas
## Vista 3/4: las ranuras orbitan en una elipse (la base del altar vista
## en perspectiva), más ancha que alta.
@export var radio_x: float = 65.0
@export var radio_y: float = 42.0
@export var radio_ranura: float = 11.0
## Las ranuras de atrás (arriba de la elipse) se ven un poco más chicas y
## tenues: refuerza la profundidad. 0 = sin efecto.
@export_range(0.0, 0.5, 0.05) var profundidad: float = 0.15


func _process(_delta: float) -> void:
	queue_redraw() # Barato: solo unos círculos. Necesario para el cooldown.


## Ranura 0 abajo al frente (más cerca de la cámara), el resto en sentido
## horario sobre la elipse.
func get_posicion_ranura(ranura: int) -> Vector2:
	var angulo: float = PI * 0.5 + TAU * ranura / gestor.cantidad_ranuras
	return Vector2(cos(angulo) * radio_x, sin(angulo) * radio_y)


## 1 al frente (abajo), 1 - profundidad atrás (arriba).
func _escala_por_profundidad(posicion: Vector2) -> float:
	var frente: float = (posicion.y / radio_y + 1.0) * 0.5 # 0 atrás, 1 al frente.
	return lerpf(1.0 - profundidad, 1.0, frente)


func _draw() -> void:
	if gestor == null:
		return

	# Vínculos primero, para que queden debajo de las ranuras.
	for i: int in gestor.cantidad_ranuras:
		for destino: int in gestor.get_ranuras_potenciadas(i):
			draw_line(get_posicion_ranura(i), get_posicion_ranura(destino),
					Color(1.0, 1.0, 1.0, 0.45), 2.0)

	# Contorno tenue de la órbita: la "base del altar".
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, radio_y / radio_x))
	draw_arc(Vector2.ZERO, radio_x, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.08), 1.5)
	draw_set_transform(Vector2.ZERO)

	var fuente: Font = ThemeDB.fallback_font
	# De atrás hacia adelante: las ranuras del frente tapan a las de atrás.
	var orden: Array[int] = []
	for i: int in gestor.cantidad_ranuras:
		orden.append(i)
	orden.sort_custom(_mas_atras_primero)
	for i: int in orden:
		var centro: Vector2 = get_posicion_ranura(i)
		var runa: RunaInstancia = gestor.get_runa(i)
		var escala: float = _escala_por_profundidad(centro)
		var radio: float = radio_ranura * escala

		if runa == null:
			draw_arc(centro, radio, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.2), 1.5)
		elif runa.es_activa():
			var color_runa: Color = runa.get_color()
			draw_circle(centro, radio, color_runa.darkened(0.65))
			var progreso: float = gestor.get_progreso_cooldown(i)
			# Cargada al 100% = brilla (HDR > 1) para anunciar el próximo disparo.
			var intensidad: float = 1.8 if progreso >= 1.0 else 1.0
			draw_circle(centro, radio * progreso, Color(color_runa.r * intensidad,
					color_runa.g * intensidad, color_runa.b * intensidad))
		else:
			var vinculado: bool = gestor.get_ranura_potenciada(i) != -1
			var color_mod: Color = runa.get_color() if vinculado else Color(0.4, 0.4, 0.45)
			draw_circle(centro, radio, color_mod)
			draw_string(fuente, centro + Vector2(-radio, 4.0), runa.get_nombre().left(1),
					HORIZONTAL_ALIGNMENT_CENTER, radio * 2.0, 12, Color(0.1, 0.1, 0.15))

		if runa != null and runa.nivel > 1:
			var color_nivel: Color = NivelRunaUI.color_de_nivel(runa.nivel)
			var brillo: float = 1.6 if runa.es_nivel_maximo() else 1.0
			draw_arc(centro, radio + 3.0, 0.0, TAU, 24, Color(color_nivel.r * brillo,
					color_nivel.g * brillo, color_nivel.b * brillo), 2.0)


func _mas_atras_primero(a: int, b: int) -> bool:
	return get_posicion_ranura(a).y < get_posicion_ranura(b).y
