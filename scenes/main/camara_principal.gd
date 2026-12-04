class_name CamaraPrincipal
extends Camera2D
## Cámara con screen shake y un leve desplazamiento hacia el mouse
## (profundidad: el suelo acompaña solo una parte, ver Main).
##
## sacudir_camara(intensidad, duracion): desplaza `offset` al azar con una
## caída cuadrática (fuerte al inicio, suave al final). Si llegan varias
## sacudidas juntas, se queda con la más intensa en vez de sumarlas, para
## que una explosión en cadena no saque la cámara de la pantalla.

@export var intensidad_maxima: float = 24.0
## Píxeles máximos que se corre la cámara hacia el mouse (0 = desactivado).
@export var desplazamiento_mouse: float = 16.0
## Suavizado del seguimiento (más alto = sigue más rápido).
@export var suavizado_mouse: float = 4.0

## Parte del offset que viene del mouse (sin el temblor).
var offset_mouse: Vector2 = Vector2.ZERO

var _intensidad: float = 0.0
var _duracion: float = 0.0
var _restante: float = 0.0


func _ready() -> void:
	add_to_group(Efectos.GRUPO_CAMARA)


func sacudir_camara(intensidad: float, duracion: float) -> void:
	if duracion <= 0.0:
		return
	var intensidad_actual: float = _intensidad * _factor()
	if intensidad >= intensidad_actual:
		_intensidad = minf(intensidad, intensidad_maxima)
		_duracion = duracion
		_restante = duracion


func _process(delta: float) -> void:
	_actualizar_offset_mouse(delta)
	var temblor: Vector2 = Vector2.ZERO
	if _restante > 0.0:
		_restante -= delta
		var fuerza: float = _intensidad * _factor()
		temblor = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * fuerza
	offset = offset_mouse + temblor


## Mouse en el centro = 0; en el borde = desplazamiento_mouse. Suavizado
## exponencial: no depende de los FPS.
func _actualizar_offset_mouse(delta: float) -> void:
	var tamano: Vector2 = get_viewport().get_visible_rect().size
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var relativo: Vector2 = ((mouse - tamano * 0.5) / (tamano * 0.5)).clampf(-1.0, 1.0)
	var objetivo: Vector2 = relativo * desplazamiento_mouse
	offset_mouse = offset_mouse.lerp(objetivo, 1.0 - exp(-suavizado_mouse * delta))


func _factor() -> float:
	if _duracion <= 0.0:
		return 0.0
	var t: float = clampf(_restante / _duracion, 0.0, 1.0)
	return t * t
