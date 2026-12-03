class_name CamaraPrincipal
extends Camera2D
## Cámara fija con screen shake.
##
## sacudir_camara(intensidad, duracion): desplaza `offset` al azar con una
## caída cuadrática (fuerte al inicio, suave al final). Si llegan varias
## sacudidas juntas, se queda con la más intensa en vez de sumarlas, para
## que una explosión en cadena no saque la cámara de la pantalla.

@export var intensidad_maxima: float = 24.0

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
	if _restante <= 0.0:
		offset = Vector2.ZERO
		return
	_restante -= delta
	var fuerza: float = _intensidad * _factor()
	offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * fuerza


func _factor() -> float:
	if _duracion <= 0.0:
		return 0.0
	var t: float = clampf(_restante / _duracion, 0.0, 1.0)
	return t * t
