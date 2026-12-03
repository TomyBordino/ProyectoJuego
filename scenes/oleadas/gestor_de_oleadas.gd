class_name GestorDeOleadas
extends Node
## Controla el ciclo de oleadas:
##   iniciar_siguiente_oleada() → combate → (tiempo agotado o X eliminados)
##   → limpia enemigos/proyectiles, apaga runas y spawner
##   → emite oleada_completada (Main abre la tienda).
##
## Escalado (n = número de oleada, la oleada 1 usa los valores base):
##   vida     = base × crecimiento_vida^(n-1)       → exponencial (1.18)
##   objetivo = base × crecimiento_cantidad^(n-1)   → exponencial suave (1.12)
##   intervalo de spawn = inicial × factor_intervalo^(n-1), con mínimo
##   grupos por spawn = 1 + (n-1) / oleadas_por_enemigo_extra
##   velocidad = base × (1 + aumento_velocidad × (n-1)) → lineal y leve
## La vida crece más rápido que cualquier mejora lineal: el jugador necesita
## combos multiplicativos (modificadores encadenados) para seguir el ritmo.
##
## Oleadas de Jefe (cada `cada_n_oleadas_jefe`): aparece el jefe, el resto
## de enemigos sale más espaciado, no hay límite de tiempo y la oleada
## termina SOLO al derrotarlo. `tiempo_actualizado` emite -1 en esas oleadas.
##
## Mezcla de arquetipos: cada EnemigoData define desde qué oleada aparece
## (`oleada_minima`) y cómo cambia su peso por oleada. Así la run introduce
## una amenaza nueva cada pocas oleadas y la mezcla se va endureciendo.

signal oleada_iniciada(numero: int)
signal oleada_completada(numero: int, recompensa: int, fue_oleada_de_jefe: bool)
signal tiempo_actualizado(segundos_restantes: int)
signal progreso_actualizado(eliminados: int, objetivo: int)

@export var spawner: EnemySpawner
@export var gestor_runas: GestorDeRunas
@export var contenedor_enemigos: Node
@export var contenedor_proyectiles: Node
## Catálogo de arquetipos que pueden aparecer en las oleadas.
@export var arquetipos: Array[EnemigoData] = []

@export_group("Condiciones de fin")
@export var duracion_oleada: float = 30.0
@export var enemigos_objetivo_base: int = 15
## Multiplicador por oleada del objetivo de eliminaciones.
@export var crecimiento_cantidad: float = 1.12

@export_group("Dificultad por oleada")
## Multiplicador de vida por oleada (1.18 → oleada 5 = x1.94, oleada 10 = x4.4).
@export var crecimiento_vida: float = 1.18
## Velocidad: lineal y leve a propósito (+3% por oleada).
@export var aumento_velocidad_por_oleada: float = 0.03
@export var intervalo_spawn_inicial: float = 1.5
@export var factor_intervalo: float = 0.92
@export var intervalo_spawn_minimo: float = 0.35
## Cada cuántas oleadas aparece un grupo extra por spawn.
@export var oleadas_por_enemigo_extra: int = 3

@export_group("Jefes")
@export var escena_jefe: PackedScene
## null = el EnemigoData que ya trae la escena del jefe.
@export var data_jefe: EnemigoData
## 5 = oleadas 5, 10, 15... Poner 1 para probar el jefe enseguida. 0 = nunca.
@export var cada_n_oleadas_jefe: int = 5
## En oleada de jefe el intervalo de spawn normal se multiplica por esto.
@export var multiplicador_intervalo_en_jefe: float = 2.0

@export_group("Recompensas")
@export var esencia_por_oleada_base: int = 20
@export var esencia_por_oleada_extra: int = 5

var numero_oleada: int = 0

var _en_curso: bool = false
var _tiempo_restante: float = 0.0
var _ultimo_segundo_emitido: int = -1
var _eliminados: int = 0
var _objetivo: int = 0
var _es_oleada_jefe: bool = false
var _jefe: Enemy = null


func _ready() -> void:
	spawner.enemy_spawned.connect(_on_enemy_spawned)


func _process(delta: float) -> void:
	if not _en_curso or _es_oleada_jefe:
		return
	_tiempo_restante -= delta
	var segundos: int = ceili(maxf(_tiempo_restante, 0.0))
	if segundos != _ultimo_segundo_emitido:
		_ultimo_segundo_emitido = segundos
		tiempo_actualizado.emit(segundos)
	if _tiempo_restante <= 0.0:
		_completar_oleada()


# --- API pública -----------------------------------------------------------

func iniciar_siguiente_oleada() -> void:
	numero_oleada += 1
	var indice: int = numero_oleada - 1

	_objetivo = roundi(enemigos_objetivo_base * pow(crecimiento_cantidad, indice))
	_eliminados = 0
	_tiempo_restante = duracion_oleada
	_ultimo_segundo_emitido = -1

	spawner.multiplicador_vida = pow(crecimiento_vida, indice)
	spawner.multiplicador_velocidad = 1.0 + aumento_velocidad_por_oleada * indice
	spawner.grupos_por_spawn = 1 + indice / maxi(oleadas_por_enemigo_extra, 1)
	_configurar_mezcla()
	spawner.set_intervalo(maxf(
			intervalo_spawn_inicial * pow(factor_intervalo, indice),
			intervalo_spawn_minimo))

	_es_oleada_jefe = es_oleada_de_jefe(numero_oleada)
	if _es_oleada_jefe:
		spawner.set_intervalo(spawner.spawn_interval * multiplicador_intervalo_en_jefe)

	_en_curso = true
	gestor_runas.set_activo(true)
	spawner.start()
	oleada_iniciada.emit(numero_oleada)
	progreso_actualizado.emit(_eliminados, _objetivo)
	if _es_oleada_jefe:
		tiempo_actualizado.emit(-1)
		_jefe = spawner.spawn_jefe(escena_jefe, data_jefe)


## Corta la oleada sin recompensa (p. ej. Game Over).
func detener() -> void:
	_en_curso = false
	spawner.stop()


func esta_en_curso() -> bool:
	return _en_curso


func es_oleada_de_jefe(numero: int) -> bool:
	return escena_jefe != null and cada_n_oleadas_jefe > 0 and numero % cada_n_oleadas_jefe == 0


func get_recompensa_oleada() -> int:
	return esencia_por_oleada_base + esencia_por_oleada_extra * (numero_oleada - 1)


## Probabilidad (0..1) de cada arquetipo en la oleada actual. Útil para UI
## ("Próxima oleada: Colosos") o depuración.
func get_mezcla_actual() -> Dictionary:
	var mezcla: Dictionary = {}
	var total: float = 0.0
	for data: EnemigoData in arquetipos:
		total += data.get_peso_para_oleada(numero_oleada)
	for data: EnemigoData in arquetipos:
		var peso: float = data.get_peso_para_oleada(numero_oleada)
		if peso > 0.0 and total > 0.0:
			mezcla[data.nombre] = peso / total
	return mezcla


# --- Interno ---------------------------------------------------------------

func _on_enemy_spawned(enemy: Enemy) -> void:
	enemy.died.connect(_on_enemy_died)


func _configurar_mezcla() -> void:
	var activos: Array[EnemigoData] = []
	var pesos: Array[float] = []
	for data: EnemigoData in arquetipos:
		var peso: float = data.get_peso_para_oleada(numero_oleada)
		if peso > 0.0:
			activos.append(data)
			pesos.append(peso)
	spawner.set_tabla_aparicion(activos, pesos)


func _on_enemy_died(enemy: Enemy, killed_by_player: bool) -> void:
	if not _en_curso:
		return
	if enemy == _jefe:
		_jefe = null
		_completar_oleada() # El jefe nunca toca el Núcleo: solo muere a manos del jugador.
		return
	if not killed_by_player or not enemy.data.cuenta_para_oleada:
		return
	_eliminados += 1
	progreso_actualizado.emit(_eliminados, _objetivo)
	if _eliminados >= _objetivo and not _es_oleada_jefe:
		_completar_oleada()


func _completar_oleada() -> void:
	if not _en_curso:
		return
	_en_curso = false
	spawner.stop()
	gestor_runas.set_activo(false)
	_limpiar(contenedor_enemigos)
	_limpiar(contenedor_proyectiles)
	oleada_completada.emit(numero_oleada, get_recompensa_oleada(), _es_oleada_jefe)


func _limpiar(contenedor: Node) -> void:
	for hijo: Node in contenedor.get_children():
		hijo.queue_free()
