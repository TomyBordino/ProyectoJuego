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
##   enemigos por spawn = 1 + (n-1) / oleadas_por_enemigo_extra
##   velocidad = base × (1 + aumento_velocidad × (n-1)) → lineal y leve
## La vida crece más rápido que cualquier mejora lineal: el jugador necesita
## combos multiplicativos (modificadores encadenados) para seguir el ritmo.

signal oleada_iniciada(numero: int)
signal oleada_completada(numero: int, recompensa: int)
signal tiempo_actualizado(segundos_restantes: int)
signal progreso_actualizado(eliminados: int, objetivo: int)

@export var spawner: EnemySpawner
@export var gestor_runas: GestorDeRunas
@export var contenedor_enemigos: Node
@export var contenedor_proyectiles: Node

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
## Cada cuántas oleadas aparece un enemigo extra por spawn.
@export var oleadas_por_enemigo_extra: int = 3

@export_group("Recompensas")
@export var esencia_por_oleada_base: int = 20
@export var esencia_por_oleada_extra: int = 5

var numero_oleada: int = 0

var _en_curso: bool = false
var _tiempo_restante: float = 0.0
var _ultimo_segundo_emitido: int = -1
var _eliminados: int = 0
var _objetivo: int = 0


func _ready() -> void:
	spawner.enemy_spawned.connect(_on_enemy_spawned)


func _process(delta: float) -> void:
	if not _en_curso:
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
	spawner.enemigos_por_spawn = 1 + indice / maxi(oleadas_por_enemigo_extra, 1)
	spawner.set_intervalo(maxf(
			intervalo_spawn_inicial * pow(factor_intervalo, indice),
			intervalo_spawn_minimo))

	_en_curso = true
	gestor_runas.set_activo(true)
	spawner.start()
	oleada_iniciada.emit(numero_oleada)
	progreso_actualizado.emit(_eliminados, _objetivo)


## Corta la oleada sin recompensa (p. ej. Game Over).
func detener() -> void:
	_en_curso = false
	spawner.stop()


func esta_en_curso() -> bool:
	return _en_curso


func get_recompensa_oleada() -> int:
	return esencia_por_oleada_base + esencia_por_oleada_extra * (numero_oleada - 1)


# --- Interno ---------------------------------------------------------------

func _on_enemy_spawned(enemy: Enemy) -> void:
	enemy.died.connect(_on_enemy_died)


func _on_enemy_died(_enemy: Enemy, killed_by_player: bool) -> void:
	if not _en_curso or not killed_by_player:
		return
	_eliminados += 1
	progreso_actualizado.emit(_eliminados, _objetivo)
	if _eliminados >= _objetivo:
		_completar_oleada()


func _completar_oleada() -> void:
	if not _en_curso:
		return
	_en_curso = false
	spawner.stop()
	gestor_runas.set_activo(false)
	_limpiar(contenedor_enemigos)
	_limpiar(contenedor_proyectiles)
	oleada_completada.emit(numero_oleada, get_recompensa_oleada())


func _limpiar(contenedor: Node) -> void:
	for hijo: Node in contenedor.get_children():
		hijo.queue_free()
