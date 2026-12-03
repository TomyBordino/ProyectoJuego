class_name PulsoSobrecarga
extends Node2D
## Habilidad activa del Núcleo (Clic izquierdo / Espacio):
## - Onda expansiva en cono hacia el cursor que empuja a los enemigos.
## - Acelera la recarga de TODAS las runas equipadas (+50% durante 3 s).
## - Recarga propia de 12 s, con una barra circular alrededor del Núcleo.
## Hijo del Núcleo: se dibuja centrado en él.

signal activado(direccion: Vector2)
signal listo
## Se intentó usar en recarga (para sonido/feedback de "todavía no").
signal en_recarga

@export var gestor: GestorDeRunas
@export var cooldown: float = 12.0

@export_group("Aceleración de runas")
@export var duracion_aceleracion: float = 3.0
## 0.5 = las recargas avanzan un 50% más rápido.
@export_range(0.0, 3.0, 0.05) var bonus_recarga: float = 0.5

@export_group("Onda")
@export var alcance: float = 260.0
@export_range(10.0, 360.0, 5.0, "suffix:°") var angulo_cono: float = 100.0
## Impulso (px/s) que recibe cada enemigo; decae con su fricción.
@export var empuje: float = 450.0
## 0 = solo empuja (no hace daño ni cuenta para el DPS).
@export var danio: int = 0
@export var sacudida: float = 6.0

@export_group("Visual")
@export var radio_barra: float = 41.0
@export var grosor_barra: float = 3.0
@export var color_barra: Color = Color(0.55, 0.9, 1.0)
@export var color_aceleracion: Color = Color(1.0, 0.8, 0.25)

## Main lo desactiva fuera del combate (tienda, reliquias).
var activo: bool = true

var _restante: float = 0.0
var _tiempo: float = 0.0
var _sacudida_barra: float = 0.0


func _ready() -> void:
	AccionesJugador.registrar()


func _unhandled_input(event: InputEvent) -> void:
	if activo and event.is_action_pressed(AccionesJugador.PULSO_SOBRECARGA):
		intentar_activar()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_tiempo += delta
	_sacudida_barra = maxf(_sacudida_barra - delta * 4.0, 0.0)
	if _restante > 0.0:
		_restante = maxf(_restante - delta, 0.0)
		if _restante == 0.0:
			listo.emit()
	queue_redraw() # Barra, brillo de "listo" e indicador de dirección.


func intentar_activar() -> bool:
	if _restante > 0.0:
		_sacudida_barra = 1.0 # Feedback: la barra tiembla.
		en_recarga.emit()
		return false

	var direccion: Vector2 = global_position.direction_to(get_global_mouse_position())
	if direccion == Vector2.ZERO:
		direccion = Vector2.UP
	var onda := OndaSobrecarga.new()
	onda.configurar(global_position, direccion, alcance, angulo_cono, empuje, danio)
	Efectos.agregar(self, onda)

	if gestor != null:
		gestor.acelerar_recarga(bonus_recarga, duracion_aceleracion)
	_restante = cooldown
	Efectos.sacudir_camara(self, sacudida, 0.15)
	activado.emit(direccion)
	return true


func esta_listo() -> bool:
	return _restante <= 0.0


## 0.0 = recién usado, 1.0 = listo.
func get_progreso() -> float:
	return 1.0 - _restante / cooldown if cooldown > 0.0 else 1.0


func _draw() -> void:
	var temblor := Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)) * _sacudida_barra
	var inicio: float = -PI * 0.5

	# Fondo de la barra.
	draw_arc(temblor, radio_barra, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.1), grosor_barra)

	if esta_listo():
		# Lista: anillo completo que late (HDR para el Glow).
		var latido: float = 1.4 + sin(_tiempo * 5.0) * 0.5
		draw_arc(temblor, radio_barra, 0.0, TAU, 48, Color(color_barra.r * latido,
				color_barra.g * latido, color_barra.b * latido), grosor_barra)
		# Indicador de hacia dónde saldría la onda.
		var direccion: Vector2 = global_position.direction_to(get_global_mouse_position())
		if direccion != Vector2.ZERO:
			var angulo: float = direccion.angle()
			var mitad: float = deg_to_rad(angulo_cono * 0.5)
			draw_arc(Vector2.ZERO, radio_barra + 6.0, angulo - mitad, angulo + mitad, 16,
					Color(color_barra, 0.35), 2.0)
	else:
		var progreso: float = get_progreso()
		draw_arc(temblor, radio_barra, inicio, inicio + TAU * progreso, 48,
				Color(color_barra, 0.55), grosor_barra)

	# Aceleración activa: arco dorado que se consume.
	if gestor != null and gestor.get_aceleracion_restante() > 0.0:
		var proporcion: float = gestor.get_aceleracion_restante() / duracion_aceleracion
		var brillo: float = 1.8
		draw_arc(Vector2.ZERO, radio_barra - 5.0, inicio, inicio + TAU * clampf(proporcion, 0.0, 1.0),
				48, Color(color_aceleracion.r * brillo, color_aceleracion.g * brillo,
				color_aceleracion.b * brillo), 2.0)
