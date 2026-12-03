class_name Projectile
extends Area2D
## Proyectil lineal. Implementa el protocolo de hechizos:
##   preparar(ContextoHechizo) ANTES de entrar al árbol.
##
## Al impactar, en este orden:
##   1. Perforación: sigue de largo (atraviesa N enemigos).
##   2. Rebote: se redirige al enemigo más cercano no golpeado.
##   3. Si no le queda ninguno, desaparece.
## Opcional: atracción gravitatoria (Orbe) mientras avanza.

@export var radius: float = 5.0
@export var lifetime: float = 2.0 ## Se reinicia en cada rebote.
@export var rango_rebote: float = 220.0
## Multiplicador HDR (>1) para que el proyectil "brille" con el Glow.
@export var intensidad_brillo: float = 2.2

@export_group("Atracción (Orbe)")
## Px/s con que arrastra enemigos cercanos hacia sí. 0 = desactivado.
@export var fuerza_atraccion: float = 0.0
@export var radio_atraccion: float = 120.0

var color: Color = Color(1.0, 0.9, 0.3)

var _contexto: ContextoHechizo
var _stats: EstadisticasHechizo
var _direction: Vector2 = Vector2.RIGHT
var _rebotes_restantes: int = 0
var _perforaciones_restantes: int = 0
var _tiempo_vivo: float = 0.0
var _terminado: bool = false
var _golpeados: Dictionary = {} ## instance_id -> true


func preparar(contexto: ContextoHechizo) -> void:
	_contexto = contexto
	_stats = contexto.stats
	_direction = contexto.direccion.normalized()
	color = _stats.color
	_rebotes_restantes = _stats.rebotes
	_perforaciones_restantes = _stats.perforacion


func _ready() -> void:
	global_position = _contexto.origen
	rotation = _direction.angle()
	var forma := CircleShape2D.new()
	forma.radius = radius
	$CollisionShape2D.shape = forma
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	global_position += _direction * _stats.velocidad_proyectil * delta
	if fuerza_atraccion > 0.0:
		_atraer_enemigos(delta)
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
	enemy.recibir_danio(_stats.crear_danio(enemy, _direction))
	_contexto.intentar_eco()

	if _perforaciones_restantes > 0:
		_perforaciones_restantes -= 1
		return
	if _rebotes_restantes > 0 and _rebotar():
		return
	_terminar()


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


func _atraer_enemigos(delta: float) -> void:
	var radio_sq: float = radio_atraccion * radio_atraccion
	for nodo: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemigo := nodo as Enemy
		if enemigo == null or enemigo.is_dying():
			continue
		if global_position.distance_squared_to(enemigo.global_position) <= radio_sq:
			enemigo.aplicar_atraccion(global_position, fuerza_atraccion * delta)


func _terminar() -> void:
	_terminado = true
	queue_free()


func _draw() -> void:
	if fuerza_atraccion > 0.0:
		draw_arc(Vector2.ZERO, radio_atraccion, 0.0, TAU, 32, Color(color, 0.15), 1.0)
	draw_circle(Vector2.ZERO, radius, _brillo(color, intensidad_brillo))
	draw_circle(Vector2.ZERO, radius * 0.5, _brillo(Color.WHITE, intensidad_brillo))


static func _brillo(base: Color, intensidad: float) -> Color:
	return Color(base.r * intensidad, base.g * intensidad, base.b * intensidad, base.a)
