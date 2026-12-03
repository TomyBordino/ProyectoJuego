class_name Projectile
extends Area2D
## Proyectil lineal con rebotes. Se configura con setup() ANTES de entrar al
## árbol y aplica su posición en _ready(), así quien lo instancia no
## necesita conocer el contenedor donde se agrega.
##
## Rebote: al impactar, si le quedan rebotes, se redirige al enemigo más
## cercano dentro de `rango_rebote` que todavía no haya golpeado.

@export var radius: float = 5.0
@export var lifetime: float = 2.0 ## Se reinicia en cada rebote.
@export var rango_rebote: float = 220.0
## Empuje aplicado al enemigo golpeado (lo reduce su resistencia_empuje).
@export var fuerza_empuje: float = 120.0
@export var color: Color = Color(1.0, 0.9, 0.3)
## Multiplicador HDR (>1) para que el proyectil "brille" con el Glow.
@export var intensidad_brillo: float = 2.2

var _start_position: Vector2 = Vector2.ZERO
var _direction: Vector2 = Vector2.RIGHT
var _speed: float = 500.0
var _damage: int = 10
var _rebotes_restantes: int = 0
var _elemento: int = Danio.SIN_ELEMENTO
var _probabilidad_critico: float = 0.0
var _multiplicador_critico: float = 2.0
var _tiempo_vivo: float = 0.0
var _terminado: bool = false
var _golpeados: Dictionary = {} ## instance_id -> true


func setup(start_position: Vector2, direction: Vector2, speed: float, damage: int,
		tint: Color = Color(1.0, 0.9, 0.3), rebotes: int = 0,
		elemento: int = Danio.SIN_ELEMENTO, probabilidad_critico: float = 0.0,
		multiplicador_critico: float = 2.0) -> void:
	_start_position = start_position
	_direction = direction.normalized()
	_speed = speed
	_damage = damage
	color = tint
	_rebotes_restantes = rebotes
	_elemento = elemento
	_probabilidad_critico = probabilidad_critico
	_multiplicador_critico = multiplicador_critico


func _ready() -> void:
	global_position = _start_position
	rotation = _direction.angle()
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	global_position += _direction * _speed * delta
	_tiempo_vivo += delta
	if _tiempo_vivo >= lifetime:
		_terminar()


func _on_area_entered(area: Area2D) -> void:
	if _terminado:
		return
	var enemy := area as Enemy
	if enemy == null or enemy.is_dying() or _golpeados.has(enemy.get_instance_id()):
		return

	_golpeados[enemy.get_instance_id()] = true
	enemy.recibir_danio(_crear_danio())

	if _rebotes_restantes > 0 and _rebotar():
		return
	_terminar()


## Cada impacto (incluidos los rebotes) tira su propio crítico.
func _crear_danio() -> Danio:
	var critico: bool = randf() < _probabilidad_critico
	var cantidad: int = roundi(_damage * _multiplicador_critico) if critico else _damage
	var danio := Danio.crear(cantidad, _elemento, _direction, fuerza_empuje)
	danio.es_critico = critico
	return danio


func _rebotar() -> bool:
	var siguiente: Enemy = _buscar_siguiente_objetivo()
	if siguiente == null:
		return false
	_rebotes_restantes -= 1
	_direction = global_position.direction_to(siguiente.global_position)
	rotation = _direction.angle()
	_tiempo_vivo = 0.0
	return true


func _buscar_siguiente_objetivo() -> Enemy:
	var mejor: Enemy = null
	var mejor_dist_sq: float = rango_rebote * rango_rebote
	for nodo: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemigo := nodo as Enemy
		if enemigo == null or enemigo.is_dying() or _golpeados.has(enemigo.get_instance_id()):
			continue
		var dist_sq: float = global_position.distance_squared_to(enemigo.global_position)
		if dist_sq < mejor_dist_sq:
			mejor_dist_sq = dist_sq
			mejor = enemigo
	return mejor


func _terminar() -> void:
	_terminado = true
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, _brillo(color, intensidad_brillo))
	draw_circle(Vector2.ZERO, radius * 0.5, _brillo(Color.WHITE, intensidad_brillo))


static func _brillo(base: Color, intensidad: float) -> Color:
	return Color(base.r * intensidad, base.g * intensidad, base.b * intensidad, base.a)
