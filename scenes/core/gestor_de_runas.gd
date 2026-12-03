class_name GestorDeRunas
extends Node2D
## Gestiona las ranuras de runas del Núcleo y lanza automáticamente cada
## runa equipada cuando su cooldown termina y hay un enemigo en rango.
##
## No agrega nada a la escena: entrega los proyectiles por la señal
## `proyectil_creado` y Main decide dónde ponerlos.

signal runa_equipada(ranura: int, runa: RunaData)
signal runa_desequipada(ranura: int, runa: RunaData)
signal runa_lanzada(ranura: int, runa: RunaData, objetivo: Node2D)
signal proyectil_creado(proyectil: Node2D)

@export_range(1, 8) var cantidad_ranuras: int = 3
@export var runas_iniciales: Array[RunaData] = []
@export var rango: float = 300.0

var _ranuras: Array[RunaData] = []
var _cooldowns_restantes: Array[float] = []
var _activo: bool = true

@onready var _area_deteccion: Area2D = $AreaDeteccion
@onready var _forma_deteccion: CollisionShape2D = $AreaDeteccion/CollisionShape2D


func _ready() -> void:
	var forma := CircleShape2D.new()
	forma.radius = rango
	_forma_deteccion.shape = forma

	_ranuras.resize(cantidad_ranuras)
	_cooldowns_restantes.resize(cantidad_ranuras)
	_cooldowns_restantes.fill(0.0)

	for i: int in mini(runas_iniciales.size(), cantidad_ranuras):
		if runas_iniciales[i] != null:
			equipar_runa(runas_iniciales[i], i)


func _physics_process(delta: float) -> void:
	if not _activo:
		return

	var objetivo: Enemy = null
	var objetivo_buscado: bool = false

	for i: int in cantidad_ranuras:
		var runa: RunaData = _ranuras[i]
		if runa == null:
			continue

		_cooldowns_restantes[i] = maxf(_cooldowns_restantes[i] - delta, 0.0)
		if _cooldowns_restantes[i] > 0.0:
			continue

		# Se busca objetivo una sola vez por frame, y solo si alguna runa está lista.
		if not objetivo_buscado:
			objetivo = buscar_objetivo_mas_cercano()
			objetivo_buscado = true
		if objetivo == null:
			return # Nadie en rango: las runas listas esperan cargadas.

		_lanzar(i, runa, objetivo)


# --- API pública -----------------------------------------------------------

## Equipa `runa` en `ranura`, reemplazando la que hubiera. Devuelve false si
## la ranura no existe.
func equipar_runa(runa: RunaData, ranura: int) -> bool:
	if runa == null or not _es_ranura_valida(ranura):
		return false
	if _ranuras[ranura] != null:
		desequipar_runa(ranura)
	_ranuras[ranura] = runa
	_cooldowns_restantes[ranura] = 0.0
	runa_equipada.emit(ranura, runa)
	return true


## Equipa en la primera ranura libre. Devuelve el índice usado o -1 si no hay.
func equipar_en_ranura_libre(runa: RunaData) -> int:
	var libre: int = _ranuras.find(null)
	if libre != -1:
		equipar_runa(runa, libre)
	return libre


## Quita la runa de `ranura` y la devuelve (null si estaba vacía).
func desequipar_runa(ranura: int) -> RunaData:
	if not _es_ranura_valida(ranura) or _ranuras[ranura] == null:
		return null
	var runa: RunaData = _ranuras[ranura]
	_ranuras[ranura] = null
	_cooldowns_restantes[ranura] = 0.0
	runa_desequipada.emit(ranura, runa)
	return runa


func get_runa(ranura: int) -> RunaData:
	return _ranuras[ranura] if _es_ranura_valida(ranura) else null


func get_runas_equipadas() -> Array[RunaData]:
	var equipadas: Array[RunaData] = []
	equipadas.assign(_ranuras.filter(func(r: RunaData) -> bool: return r != null))
	return equipadas


## 0.0 = recién lanzada, 1.0 = lista. Útil para la UI de ranuras.
func get_progreso_cooldown(ranura: int) -> float:
	var runa: RunaData = get_runa(ranura)
	if runa == null or runa.cooldown <= 0.0:
		return 1.0
	return 1.0 - (_cooldowns_restantes[ranura] / runa.cooldown)


func set_activo(activo: bool) -> void:
	_activo = activo


func buscar_objetivo_mas_cercano() -> Enemy:
	var mas_cercano: Enemy = null
	var menor_dist_sq: float = INF
	for area: Area2D in _area_deteccion.get_overlapping_areas():
		var enemigo := area as Enemy
		if enemigo == null or enemigo.is_dying():
			continue
		var dist_sq: float = global_position.distance_squared_to(enemigo.global_position)
		if dist_sq < menor_dist_sq:
			menor_dist_sq = dist_sq
			mas_cercano = enemigo
	return mas_cercano


# --- Interno ---------------------------------------------------------------

func _lanzar(ranura: int, runa: RunaData, objetivo: Enemy) -> void:
	for nodo: Node2D in runa.lanzar(global_position, objetivo):
		proyectil_creado.emit(nodo)
	_cooldowns_restantes[ranura] = runa.cooldown
	runa_lanzada.emit(ranura, runa, objetivo)


func _es_ranura_valida(ranura: int) -> bool:
	return ranura >= 0 and ranura < cantidad_ranuras
