class_name GestorDeRunas
extends Node2D
## Gestiona el anillo de ranuras del Núcleo.
##
## Las ranuras forman un anillo: la ranura 0 está arriba y los índices
## avanzan en sentido horario. La "izquierda" de una ranura es la anterior
## (i - 1, con vuelta). Un MODIFICADOR potencia a la ACTIVA de su izquierda;
## si `encadenar_modificadores` está activo, varios modificadores seguidos
## apilan sus bonus sobre la misma ACTIVA:
##
##   [Bola de Fuego] → [+1 proyectil] → [+25% daño] → [Chispa] → ...
##
## Una ranura vacía o una ACTIVA cortan la cadena.
##
## Las ranuras guardan RunaInstancia (plantilla RunaData + nivel). Al
## disparar se usan sus valores actuales (obtener_danyo_actual() y
## obtener_cooldown_actual()) y el nivel viaja al proyectil (nivel_origen).
##
## Interacción del jugador:
## - `objetivo_prioritario` (Enfoque de Prioridad): si está vivo y dentro
##   del alcance de una runa, esa runa le dispara antes que al más cercano.
## - `acelerar_recarga()` (Pulso de Sobrecarga): las recargas avanzan más
##   rápido durante unos segundos.

signal runa_equipada(ranura: int, runa: RunaInstancia)
signal runa_desequipada(ranura: int, runa: RunaInstancia)
signal runa_lanzada(ranura: int, runa: RunaInstancia, objetivo: Node2D)
## Una runa equipada absorbió una copia y subió de nivel.
signal runa_fusionada(ranura: int, runa: RunaInstancia)
signal proyectil_creado(proyectil: Node2D)
## Se emite cada vez que cambia el anillo (útil para refrescar la UI).
signal estadisticas_recalculadas
signal objetivo_prioritario_cambiado(enemigo: Enemy)

@export_range(1, 12) var cantidad_ranuras: int = 6
## Plantillas. Puede contener huecos vacíos (<empty>) para dejar ranuras
## libres. Se convierten en RunaInstancia Nv.1 al configurar.
@export var runas_iniciales: Array[RunaData] = []
## Alcance por defecto. El área de detección crece hasta el mayor `alcance`
## de las runas equipadas (p. ej. Lanza Prismática).
@export var rango: float = 300.0
## true: varios modificadores seguidos se apilan sobre la misma ACTIVA.
## false: solo cuenta el modificador inmediatamente a la derecha de la ACTIVA.
@export var encadenar_modificadores: bool = true

var _ranuras: Array[RunaInstancia] = []
var _estadisticas: Array[EstadisticasHechizo] = [] ## Solo en ranuras ACTIVA.
## Por modificador: índices de las ACTIVAS que potencia (vacío = ninguna).
## Normalmente 0 o 1; con la reliquia Anillo Espejado pueden ser 2.
var _ranuras_potenciadas: Array[PackedInt32Array] = []
var _cooldowns_restantes: Array[float] = []
var _activo: bool = true
var _forma: CircleShape2D

## Lo asigna el Núcleo: func(cantidad: int) -> bool. Paga costos de vida
## (Núcleo Inestable); devuelve false si no puede pagar.
var pago_vida: Callable

## Enemigo marcado por el jugador (null = ninguno). Lo asigna EnfoquePrioridad.
var objetivo_prioritario: Enemy = null:
	set(valor):
		if valor == objetivo_prioritario:
			return
		objetivo_prioritario = valor
		objetivo_prioritario_cambiado.emit(valor)

## Medidor de DPS: segundos de combate de la oleada actual.
var tiempo_combate_ronda: float = 0.0
var combate_activo: bool = false

## Velocidad a la que avanzan las recargas (1.0 normal, 1.5 = +50%).
var _velocidad_recarga: float = 1.0
var _aceleracion_restante: float = 0.0

## Estadísticas globales del Núcleo (Poder Arcano, Celeridad...). Las
## asigna Core; null = sin bonus.
var estadisticas_nucleo: NucleoStats = null:
	set(valor):
		if estadisticas_nucleo != null and estadisticas_nucleo.cambiadas.is_connected(_recalcular_estadisticas):
			estadisticas_nucleo.cambiadas.disconnect(_recalcular_estadisticas)
		estadisticas_nucleo = valor
		if valor != null:
			valor.cambiadas.connect(_recalcular_estadisticas)
		if is_node_ready():
			_recalcular_estadisticas()

## Bonus de daño por elemento del Núcleo elegido {RunaData.Elemento: 0.2}.
var _bonus_por_elemento: Dictionary = {}

@onready var _area_deteccion: Area2D = $AreaDeteccion
@onready var _forma_deteccion: CollisionShape2D = $AreaDeteccion/CollisionShape2D


func _ready() -> void:
	_forma = CircleShape2D.new()
	_forma.radius = rango
	_forma_deteccion.shape = _forma
	reconfigurar(cantidad_ranuras, runas_iniciales)


func _process(delta: float) -> void:
	if combate_activo:
		tiempo_combate_ronda += delta


func _physics_process(delta: float) -> void:
	if not _activo:
		return

	if _aceleracion_restante > 0.0:
		_aceleracion_restante -= delta
		if _aceleracion_restante <= 0.0:
			_aceleracion_restante = 0.0
			_velocidad_recarga = 1.0
	var avance: float = delta * _velocidad_recarga

	for i: int in cantidad_ranuras:
		var stats: EstadisticasHechizo = _estadisticas[i]
		if stats == null:
			continue # Vacía o modificador: no dispara.

		_cooldowns_restantes[i] = maxf(_cooldowns_restantes[i] - avance, 0.0)
		if _cooldowns_restantes[i] > 0.0:
			continue

		# Cada runa busca dentro de SU alcance (el prioritario primero); si
		# nadie está, espera cargada.
		var objetivo: Enemy = buscar_objetivo_mas_cercano(stats.alcance)
		if objetivo == null or not _pagar_costo(stats):
			continue
		_lanzar(i, objetivo)
		_cooldowns_restantes[i] = stats.get_cooldown()


# --- API pública -----------------------------------------------------------

## Reinicia el anillo con otra cantidad de ranuras y otras runas (meta-
## progresión: núcleo elegido + mejora "Anillo Expandido").
func reconfigurar(cantidad: int, runas: Array[RunaData]) -> void:
	cantidad_ranuras = clampi(cantidad, 1, 12)
	for arreglo: Array in [_ranuras, _estadisticas, _ranuras_potenciadas, _cooldowns_restantes]:
		arreglo.clear()
		arreglo.resize(cantidad_ranuras)
	_cooldowns_restantes.fill(0.0)
	for i: int in mini(runas.size(), cantidad_ranuras):
		_ranuras[i] = RunaInstancia.crear(runas[i]) if runas[i] != null else null
	_recalcular_estadisticas()


## Cambia la cantidad de ranuras CONSERVANDO las runas (desbloquear una
## ranura en la tienda). Si se achica, las runas sobrantes se pierden.
func set_cantidad_ranuras(cantidad: int) -> void:
	cantidad = clampi(cantidad, 1, 12)
	if cantidad == cantidad_ranuras:
		return
	cantidad_ranuras = cantidad
	_ranuras.resize(cantidad)
	_estadisticas.resize(cantidad)
	_ranuras_potenciadas.resize(cantidad)
	var anterior: int = _cooldowns_restantes.size()
	_cooldowns_restantes.resize(cantidad)
	for i: int in range(anterior, cantidad):
		_cooldowns_restantes[i] = 0.0
	_recalcular_estadisticas()


func set_bonus_por_elemento(bonus: Dictionary) -> void:
	_bonus_por_elemento = bonus
	_recalcular_estadisticas()


func equipar_runa(runa: RunaInstancia, ranura: int) -> bool:
	if runa == null or not _es_ranura_valida(ranura):
		return false
	var anterior: RunaInstancia = _ranuras[ranura]
	if anterior != null:
		runa_desequipada.emit(ranura, anterior)
	_ranuras[ranura] = runa
	_cooldowns_restantes[ranura] = 0.0
	_recalcular_estadisticas()
	runa_equipada.emit(ranura, runa)
	return true


func equipar_en_ranura_libre(runa: RunaInstancia) -> int:
	var libre: int = _ranuras.find(null)
	if libre != -1:
		equipar_runa(runa, libre)
	return libre


func desequipar_runa(ranura: int) -> RunaInstancia:
	if not _es_ranura_valida(ranura) or _ranuras[ranura] == null:
		return null
	var runa: RunaInstancia = _ranuras[ranura]
	_ranuras[ranura] = null
	_recalcular_estadisticas()
	runa_desequipada.emit(ranura, runa)
	return runa


## Mueve runas dentro del anillo: la base de la decisión estratégica.
func intercambiar_ranuras(a: int, b: int) -> void:
	if not _es_ranura_valida(a) or not _es_ranura_valida(b) or a == b:
		return
	var temporal: RunaInstancia = _ranuras[a]
	_ranuras[a] = _ranuras[b]
	_ranuras[b] = temporal
	var cooldown_temporal: float = _cooldowns_restantes[a]
	_cooldowns_restantes[a] = _cooldowns_restantes[b]
	_cooldowns_restantes[b] = cooldown_temporal
	_recalcular_estadisticas()


func get_runa(ranura: int) -> RunaInstancia:
	return _ranuras[ranura] if _es_ranura_valida(ranura) else null


func get_runas_equipadas() -> Array[RunaInstancia]:
	var equipadas: Array[RunaInstancia] = []
	equipadas.assign(_ranuras.filter(func(r: RunaInstancia) -> bool: return r != null))
	return equipadas


# --- Fusión ----------------------------------------------------------------

## Primera ranura cuya runa puede absorber una copia de `data` (mismo id y
## Nv.1 o Nv.2), o -1.
func buscar_ranura_fusionable(data: RunaData) -> int:
	for i: int in cantidad_ranuras:
		if _ranuras[i] != null and _ranuras[i].puede_absorber(data):
			return i
	return -1


## La runa de `ranura` absorbe `copias` copias de sí misma (compra en la
## tienda o fusión con otra instancia). Emite `runa_fusionada`.
func fusionar_en_ranura(ranura: int, copias: int = 1) -> bool:
	var runa: RunaInstancia = get_runa(ranura)
	if runa == null or not runa.absorber(copias):
		return false
	_recalcular_estadisticas()
	runa_fusionada.emit(ranura, runa)
	return true


## Estadísticas finales (con modificadores) de una ACTIVA, o null.
func get_estadisticas(ranura: int) -> EstadisticasHechizo:
	return _estadisticas[ranura] if _es_ranura_valida(ranura) else null


## Para un MODIFICADOR: índice de la ACTIVA que potencia, o -1 si no
## potencia a ninguna (está "desperdiciado").
func get_ranura_potenciada(ranura: int) -> int:
	var destinos: PackedInt32Array = get_ranuras_potenciadas(ranura)
	return destinos[0] if not destinos.is_empty() else -1


## Todas las ACTIVAS que potencia un MODIFICADOR (Anillo Espejado: hasta 2).
func get_ranuras_potenciadas(ranura: int) -> PackedInt32Array:
	if not _es_ranura_valida(ranura):
		return PackedInt32Array()
	return _ranuras_potenciadas[ranura]


# --- Medidor de DPS ----------------------------------------------------------

## Al empezar la oleada: reinicia el cronómetro y las métricas del anillo.
func iniciar_registro_ronda() -> void:
	tiempo_combate_ronda = 0.0
	combate_activo = true
	for instancia: RunaInstancia in _ranuras:
		if instancia != null:
			instancia.reiniciar_metricas_ronda(true)


func finalizar_registro_ronda() -> void:
	combate_activo = false


## Desglose de la oleada, ordenado de mayor a menor daño. Una fila por
## runa ACTIVA del anillo y por cada runa de `otras_runas` (la reserva) que
## haya peleado en la oleada (p. ej. la moviste en la tienda):
##   {slot (-1 = reserva), nombre, elemento, danyo, dps, porcentaje 0-100, bajas}
func obtener_reporte_dps(otras_runas: Array[RunaInstancia] = []) -> Array[Dictionary]:
	var filas: Array = [] # [slot, instancia]
	for i: int in cantidad_ranuras:
		if _ranuras[i] != null and _ranuras[i].es_activa():
			filas.append([i, _ranuras[i]])
	for instancia: RunaInstancia in otras_runas:
		if instancia != null and instancia.es_activa() \
				and (instancia.participo_ronda or instancia.danyo_ronda > 0.0):
			filas.append([-1, instancia])

	var danyo_total_ronda: float = 0.0
	for fila: Array in filas:
		danyo_total_ronda += (fila[1] as RunaInstancia).danyo_ronda

	var duracion: float = maxf(1.0, tiempo_combate_ronda)
	var reporte: Array[Dictionary] = []
	for fila: Array in filas:
		var instancia: RunaInstancia = fila[1]
		reporte.append({
			"slot": int(fila[0]),
			"nombre": instancia.get_nombre(),
			"elemento": instancia.data.elemento,
			"danyo": instancia.danyo_ronda,
			"dps": instancia.danyo_ronda / duracion,
			"porcentaje": instancia.danyo_ronda / danyo_total_ronda * 100.0
					if danyo_total_ronda > 0.0 else 0.0,
			"bajas": instancia.bajas_ronda,
		})
	reporte.sort_custom(_mayor_danyo_primero)
	return reporte


func _mayor_danyo_primero(a: Dictionary, b: Dictionary) -> bool:
	return float(a["danyo"]) > float(b["danyo"])


## Fuerza el recálculo (p. ej. al obtener una reliquia que cambia las reglas).
func refrescar_estadisticas() -> void:
	_recalcular_estadisticas()


## 0.0 = recién lanzada, 1.0 = lista.
func get_progreso_cooldown(ranura: int) -> float:
	var stats: EstadisticasHechizo = get_estadisticas(ranura)
	if stats == null:
		return 1.0
	return 1.0 - (_cooldowns_restantes[ranura] / stats.get_cooldown())


## Eco Elemental: relanza la runa de `ranura` gratis (sin cooldown ni costo).
## Las réplicas no pueden generar otras réplicas.
func lanzar_replica(ranura: int) -> void:
	if not _activo or not _es_ranura_valida(ranura) or _estadisticas[ranura] == null:
		return
	var objetivo: Enemy = buscar_objetivo_mas_cercano(_estadisticas[ranura].alcance)
	if objetivo != null:
		_lanzar(ranura, objetivo, true)


## Sinergia Arcano 4: todas las ACTIVAS disparan a la vez, gratis (como
## réplicas: sin cooldown, costo de vida ni Eco). Devuelve true si al menos
## una tenía objetivo.
func lanzar_todas() -> bool:
	if not _activo:
		return false
	var disparo: bool = false
	for i: int in cantidad_ranuras:
		if _estadisticas[i] == null:
			continue
		var objetivo: Enemy = buscar_objetivo_mas_cercano(_estadisticas[i].alcance)
		if objetivo != null:
			_lanzar(i, objetivo, true)
			disparo = true
	return disparo


func set_activo(activo: bool) -> void:
	_activo = activo


## Pulso de Sobrecarga: durante `duracion` las recargas avanzan
## (1 + bonus) veces más rápido. Si ya estaba acelerado, se renueva.
func acelerar_recarga(bonus: float, duracion: float) -> void:
	_velocidad_recarga = maxf(_velocidad_recarga, 1.0 + bonus)
	_aceleracion_restante = maxf(_aceleracion_restante, duracion)


func get_aceleracion_restante() -> float:
	return _aceleracion_restante


func esta_acelerado() -> bool:
	return _aceleracion_restante > 0.0


## true si alguna runa ACTIVA equipada llega a `enemigo`.
func esta_en_alcance(enemigo: Node2D) -> bool:
	if not is_instance_valid(enemigo):
		return false
	var distancia: float = global_position.distance_to(enemigo.global_position)
	for stats: EstadisticasHechizo in _estadisticas:
		if stats != null and distancia <= stats.alcance:
			return true
	return false


func buscar_objetivo_mas_cercano(alcance: float = -1.0) -> Enemy:
	var limite: float = rango if alcance <= 0.0 else alcance
	# Enfoque de Prioridad: si el marcado está vivo y a tiro, es el elegido.
	if _prioritario_valido() and global_position.distance_squared_to(
			objetivo_prioritario.global_position) <= limite * limite:
		return objetivo_prioritario
	var mas_cercano: Enemy = null
	var menor_dist_sq: float = limite * limite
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

func _prioritario_valido() -> bool:
	if objetivo_prioritario == null:
		return false
	if not is_instance_valid(objetivo_prioritario) or objetivo_prioritario.is_dying():
		objetivo_prioritario = null
		return false
	return true


func _recalcular_estadisticas() -> void:
	_estadisticas.fill(null)
	for i: int in cantidad_ranuras:
		_ranuras_potenciadas[i] = PackedInt32Array()
	var bidireccional: bool = EstadoPartida.hay_reliquia(
			ReliquiaData.Efecto.MODIFICADORES_BIDIRECCIONALES)
	# Sinergias Elementales: piezas por elemento en el anillo actual.
	var conteos_sinergia: Dictionary = SinergiaManager.contar(_ranuras)

	for i: int in cantidad_ranuras:
		var runa: RunaInstancia = _ranuras[i]
		if runa == null or not runa.es_activa():
			continue

		# Daño y recarga ya escalados por nivel (obtener_danyo_actual /
		# obtener_cooldown_actual); después se suman los modificadores.
		var stats: EstadisticasHechizo = runa.crear_estadisticas()
		stats.multiplicador_danio += float(_bonus_por_elemento.get(int(runa.data.elemento), 0.0))
		SinergiaManager.aplicar_a_stats(stats, conteos_sinergia)
		if estadisticas_nucleo != null: # Poder Arcano y Celeridad del Núcleo.
			stats.multiplicador_global_danio = estadisticas_nucleo.get_multiplicador_danio()
			stats.multiplicador_global_cooldown = estadisticas_nucleo.get_multiplicador_cooldown()
			# Maestría "Precisión" (nivel del Núcleo).
			stats.probabilidad_critico += estadisticas_nucleo.bonus_prob_critico
			stats.multiplicador_critico += estadisticas_nucleo.bonus_danio_critico
		var aplicados: Dictionary = {} # Evita aplicar 2 veces el mismo modificador.
		# Hacia la derecha: cada modificador tiene a esta ACTIVA a su izquierda.
		_aplicar_cadena(i, stats, 1, aplicados)
		# Anillo Espejado: también los modificadores a su izquierda.
		if bidireccional:
			_aplicar_cadena(i, stats, -1, aplicados)

		_estadisticas[i] = stats
		_cooldowns_restantes[i] = minf(_cooldowns_restantes[i], stats.get_cooldown())

	_actualizar_area_deteccion()
	estadisticas_recalculadas.emit()


## Recorre desde la ACTIVA `origen` en `sentido` (+1 derecha, -1 izquierda)
## aplicando modificadores contiguos hasta una vacía u otra ACTIVA.
func _aplicar_cadena(origen: int, stats: EstadisticasHechizo, sentido: int,
		aplicados: Dictionary) -> void:
	var j: int = _avanzar(origen, sentido)
	while j != origen:
		var vecina: RunaInstancia = _ranuras[j]
		if vecina == null or not vecina.es_modificador():
			return
		if not aplicados.has(j):
			aplicados[j] = true
			vecina.aplicar_modificador(stats)
			# PackedInt32Array se copia por valor: modificar y reasignar.
			var destinos: PackedInt32Array = _ranuras_potenciadas[j]
			destinos.append(origen)
			_ranuras_potenciadas[j] = destinos
		if not encadenar_modificadores:
			return
		j = _avanzar(j, sentido)


func _actualizar_area_deteccion() -> void:
	var radio: float = rango
	for stats: EstadisticasHechizo in _estadisticas:
		if stats != null:
			radio = maxf(radio, stats.alcance)
	if _forma != null:
		_forma.radius = radio


func _pagar_costo(stats: EstadisticasHechizo) -> bool:
	if stats.costo_vida_por_disparo <= 0 or not pago_vida.is_valid():
		return true
	return pago_vida.call(stats.costo_vida_por_disparo)


func _lanzar(ranura: int, objetivo: Enemy, es_replica: bool = false) -> void:
	var runa: RunaInstancia = _ranuras[ranura]
	var stats: EstadisticasHechizo = _estadisticas[ranura]
	# RunaInstancia.lanzar pasa su nivel a cada hechizo (nivel_origen).
	for nodo: Node2D in runa.lanzar(global_position, objetivo, stats, self, ranura, es_replica):
		proyectil_creado.emit(nodo)
	runa_lanzada.emit(ranura, runa, objetivo)


func _siguiente(ranura: int) -> int:
	return _avanzar(ranura, 1)


func _avanzar(ranura: int, sentido: int) -> int:
	return posmod(ranura + sentido, cantidad_ranuras)


func _es_ranura_valida(ranura: int) -> bool:
	return ranura >= 0 and ranura < cantidad_ranuras
