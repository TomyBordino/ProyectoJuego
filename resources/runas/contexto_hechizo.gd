class_name ContextoHechizo
extends RefCounted
## Todo lo que necesita una instancia de hechizo (proyectil, rayo, onda...)
## para ejecutarse. RunaData lo crea y se lo pasa a `preparar()`.
##
## Protocolo de escenas de hechizo: el nodo raíz debe implementar
##   func preparar(contexto: ContextoHechizo) -> void
## y aplicar origen/posición en su _ready().

var origen: Vector2 = Vector2.ZERO
var direccion: Vector2 = Vector2.RIGHT
var objetivo: Node2D = null
var stats: EstadisticasHechizo
## Índice dentro del abanico (0..total-1).
var indice: int = 0
var total: int = 1
var lanzador: GestorDeRunas = null
var ranura: int = -1
## Las réplicas (Eco) son gratis y no pueden generar más réplicas.
var es_replica: bool = false
## Nivel de la runa que lanzó el hechizo (1..3). En 3 se activa su evolución.
var nivel_origen: int = 1

var _eco_resuelto: bool = false


## Llamar en el PRIMER impacto del hechizo: tira una vez la probabilidad de
## Eco. La réplica se lanza diferida (estamos dentro de un callback físico).
func intentar_eco() -> void:
	if _eco_resuelto or es_replica or stats.probabilidad_eco <= 0.0:
		return
	_eco_resuelto = true
	if randf() < stats.probabilidad_eco and is_instance_valid(lanzador):
		lanzador.lanzar_replica.call_deferred(ranura)
