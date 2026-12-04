class_name EstadoPartida
extends Node
## Estado de la run que sobrevive entre oleadas: la Esencia (oro), la
## reserva de runas compradas pero no equipadas y las Reliquias de Jefe.
##
## `EstadoPartida.actual` apunta a la partida en curso, para que sistemas
## lejanos (estados de enemigos, críticos) consulten reliquias sin cadenas
## de referencias. Fuera de una partida vale null y todo responde "sin efecto".

signal esencia_cambiada(esencia: int)
signal reserva_cambiada
## Una runa de la reserva absorbió una copia y subió de nivel.
signal runa_fusionada(indice: int, runa: RunaInstancia)
signal reliquias_cambiadas

## Tope de Esencia por visita a la tienda del Cáliz de la Usura.
const TOPE_INTERES: int = 15

static var actual: EstadoPartida = null

@export var esencia_inicial: int = 0
@export_range(1, 12) var tamanio_reserva: int = 4

var esencia: int = 0
var reserva: Array[RunaInstancia] = []
var reliquias: Array[ReliquiaData] = []


func _enter_tree() -> void:
	actual = self


func _exit_tree() -> void:
	if actual == self:
		actual = null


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

func get_runa_reserva(indice: int) -> RunaInstancia:
	return reserva[indice] if indice >= 0 and indice < reserva.size() else null


## Pone (o con null, quita) una runa en una casilla de la reserva.
func set_runa_reserva(indice: int, runa: RunaInstancia) -> void:
	if indice < 0 or indice >= reserva.size():
		return
	reserva[indice] = runa
	reserva_cambiada.emit()


func indice_reserva_libre() -> int:
	return reserva.find(null)


## Índice de la reserva cuya runa puede absorber una copia de `data`, o -1.
func buscar_reserva_fusionable(data: RunaData) -> int:
	for i: int in reserva.size():
		if reserva[i] != null and reserva[i].puede_absorber(data):
			return i
	return -1


func fusionar_en_reserva(indice: int, copias: int = 1) -> bool:
	var runa: RunaInstancia = get_runa_reserva(indice)
	if runa == null or not runa.absorber(copias):
		return false
	reserva_cambiada.emit()
	runa_fusionada.emit(indice, runa)
	return true


# --- Medidor de daño -----------------------------------------------------------

## Las métricas viven en cada RunaInstancia; acá solo se reinician las de
## la reserva (las del anillo las reinicia GestorDeRunas).
func reiniciar_metricas_reserva() -> void:
	for runa: RunaInstancia in reserva:
		if runa != null:
			runa.reiniciar_metricas_ronda(false)


# --- Reliquias -----------------------------------------------------------------

func agregar_reliquia(reliquia: ReliquiaData) -> void:
	if reliquia == null or reliquia in reliquias:
		return
	reliquias.append(reliquia)
	reliquias_cambiadas.emit()


func tiene_efecto(efecto: ReliquiaData.Efecto) -> bool:
	for reliquia: ReliquiaData in reliquias:
		if reliquia.efecto == efecto:
			return true
	return false


func get_valor_efecto(efecto: ReliquiaData.Efecto) -> float:
	var total: float = 0.0
	for reliquia: ReliquiaData in reliquias:
		if reliquia.efecto == efecto:
			total += reliquia.valor
	return total


## Cáliz de la Usura: llamar al abrir la tienda. Devuelve lo ganado.
func aplicar_interes() -> int:
	var porcentaje: float = get_valor_efecto(ReliquiaData.Efecto.INTERES_COMPUESTO)
	var ganancia: int = mini(floori(esencia * porcentaje), TOPE_INTERES)
	agregar_esencia(ganancia)
	return ganancia


## Mejora permanente "Interés Arcano": % de la Esencia sin gastar al
## cerrar la oleada (el tope de 20% lo aplica SaveManager).
func aplicar_interes_meta(porcentaje: float) -> int:
	var ganancia: int = floori(esencia * maxf(porcentaje, 0.0))
	agregar_esencia(ganancia)
	return ganancia


static func hay_reliquia(efecto: ReliquiaData.Efecto) -> bool:
	return actual != null and actual.tiene_efecto(efecto)


static func valor_reliquia(efecto: ReliquiaData.Efecto) -> float:
	return actual.get_valor_efecto(efecto) if actual != null else 0.0


## Lo llaman las reacciones elementales (Sobrecarga). Piedra Alquímica.
static func notificar_reaccion() -> void:
	if actual != null:
		actual.agregar_esencia(roundi(actual.get_valor_efecto(ReliquiaData.Efecto.ESENCIA_POR_REACCION)))
