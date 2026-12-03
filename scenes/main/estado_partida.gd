class_name EstadoPartida
extends Node
## Estado de la run que sobrevive entre oleadas: la Esencia (oro) y la
## reserva de runas compradas pero no equipadas. Solo datos + señales.

signal esencia_cambiada(esencia: int)
signal reserva_cambiada

@export var esencia_inicial: int = 0
@export_range(1, 12) var tamanio_reserva: int = 4

var esencia: int = 0
var reserva: Array[RunaData] = []


func _ready() -> void:
	esencia = esencia_inicial
	reserva.resize(tamanio_reserva)


# --- Esencia ---------------------------------------------------------------

func puede_pagar(costo: int) -> bool:
	return esencia >= costo


func gastar_esencia(costo: int) -> bool:
	if not puede_pagar(costo):
		return false
	esencia -= costo
	esencia_cambiada.emit(esencia)
	return true


func agregar_esencia(cantidad: int) -> void:
	if cantidad <= 0:
		return
	esencia += cantidad
	esencia_cambiada.emit(esencia)


# --- Reserva ---------------------------------------------------------------

func get_runa_reserva(indice: int) -> RunaData:
	return reserva[indice] if indice >= 0 and indice < reserva.size() else null


## Pone (o con null, quita) una runa en una casilla de la reserva.
func set_runa_reserva(indice: int, runa: RunaData) -> void:
	if indice < 0 or indice >= reserva.size():
		return
	reserva[indice] = runa
	reserva_cambiada.emit()


func indice_reserva_libre() -> int:
	return reserva.find(null)
