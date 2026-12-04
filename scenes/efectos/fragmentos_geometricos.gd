class_name FragmentosGeometricos
extends Node2D
## Muerte por fragmentación: 4–6 triángulos (Polygon2D) del color del enemigo
## salen disparados con rotación, frenan por fricción y se desvanecen en
## `duracion`. Se agrega a la capa de efectos (Efectos.agregar), así
## sobrevive al enemigo.

@export var duracion: float = 0.35
## Fricción exponencial (más alto = frenan antes).
@export var friccion: float = 6.0
@export var intensidad_hdr: float = 1.5

var _piezas: Array[Polygon2D] = []
var _velocidades: Array[Vector2] = []
var _giros: Array[float] = []
var _tiempo: float = 0.0


func configurar(posicion: Vector2, color: Color, radio: float, cantidad: int = 5) -> void:
	global_position = posicion
	var brillo := Color(color.r * intensidad_hdr, color.g * intensidad_hdr,
			color.b * intensidad_hdr)
	var tamano: float = clampf(radio * 0.55, 3.0, 14.0)
	for i: int in cantidad:
		# Repartidos alrededor del círculo con algo de azar.
		var angulo: float = TAU * (i + randf_range(-0.3, 0.3)) / cantidad
		var direccion: Vector2 = Vector2.from_angle(angulo)
		var pieza := Polygon2D.new()
		pieza.polygon = PackedVector2Array([
			Vector2(tamano, 0.0),
			Vector2(-tamano * 0.6, tamano * randf_range(0.4, 0.8)),
			Vector2(-tamano * 0.6, -tamano * randf_range(0.4, 0.8)),
		])
		pieza.color = brillo
		pieza.position = direccion * radio * 0.4
		pieza.rotation = randf() * TAU
		add_child(pieza)
		_piezas.append(pieza)
		_velocidades.append(direccion * randf_range(140.0, 260.0) * clampf(radio / 14.0, 0.7, 1.6))
		_giros.append(randf_range(-12.0, 12.0))


func _process(delta: float) -> void:
	_tiempo += delta
	var amortiguacion: float = exp(-friccion * delta)
	for i: int in _piezas.size():
		_velocidades[i] *= amortiguacion
		_piezas[i].position += _velocidades[i] * delta
		_piezas[i].rotation += _giros[i] * delta
	var t: float = clampf(_tiempo / duracion, 0.0, 1.0)
	modulate.a = 1.0 - t * t
	var escala: Vector2 = Vector2.ONE * lerpf(1.0, 0.6, t) # Se achican al apagarse.
	for pieza: Polygon2D in _piezas:
		pieza.scale = escala
	if _tiempo >= duracion:
		queue_free()
