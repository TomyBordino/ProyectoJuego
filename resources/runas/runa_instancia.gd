class_name RunaInstancia
extends RefCounted
## Una runa que el jugador POSEE en esta partida (equipada en el anillo o en
## la reserva). Apunta a su plantilla RunaData, que nunca se modifica, y
## guarda el estado propio: nivel y copias absorbidas.
##
## FUSIÓN: cada copia extra con el mismo `id` se absorbe y sube un nivel
## (1 copia = Nv.1, 2 = Nv.2, 3 = Nv.3). Al llegar a Nv.3 la runa
## EVOLUCIONA: cambia a `nombre_evolucion` y desbloquea su `evolucion`.
##
## Escalado (por nivel por encima del 1, compuesto):
##   ACTIVA: daño x1.6, recarga x0.9.
##   MODIFICADOR: bonus x1.5 en Nv.2 y x2 en Nv.3.

## Emitida por la propia instancia al absorber una copia.
signal nivel_subido(nuevo_nivel: int)
signal glifos_cambiados

## Glifos de habilidad que admite cada runa ACTIVA.
const MAX_GLIFOS: int = 2

var data: RunaData
var nivel: int = 1
## Copias de Nivel 1 que la forman (precio de venta y nivel resultante).
var copias: int = 1
## Glifos grabados sobre ESTA runa (se conservan al subir de nivel).
var glifos: Array[GlifoMejoraData] = []

# --- Métricas de daño (medidor de DPS) ---
## Daño real infligido en la oleada actual / en toda la partida. Lo suma el
## enemigo al recibir un golpe cuya `Danio.fuente` es esta instancia, así el
## dato sigue a la runa aunque la muevas de ranura.
var danyo_ronda: float = 0.0
var danyo_total_partida: float = 0.0
var bajas_ronda: int = 0
## true si estuvo equipada al empezar la oleada (muestra 0 en vez de nada).
var participo_ronda: bool = false


static func crear(p_data: RunaData, p_nivel: int = 1) -> RunaInstancia:
	var instancia := RunaInstancia.new()
	instancia.data = p_data
	instancia.nivel = clampi(p_nivel, 1, RunaData.NIVEL_MAXIMO)
	instancia.copias = instancia.nivel
	return instancia


# --- Identidad y fusión --------------------------------------------------------

func get_id() -> String:
	return data.get_id()


func es_misma_runa(otra_data: RunaData) -> bool:
	return otra_data != null and otra_data.get_id() == get_id()


func es_nivel_maximo() -> bool:
	return nivel >= RunaData.NIVEL_MAXIMO


## Puede absorber una copia (de la tienda o de otra instancia) de su id.
func puede_absorber(otra_data: RunaData) -> bool:
	return es_misma_runa(otra_data) and not es_nivel_maximo()


func puede_fusionarse_con(otra: RunaInstancia) -> bool:
	return otra != null and otra != self and puede_absorber(otra.data) \
			and not otra.es_nivel_maximo()


## Absorbe `cantidad_copias` copias y recalcula el nivel. Devuelve true si
## subió de nivel.
func absorber(cantidad_copias: int = 1) -> bool:
	if es_nivel_maximo() or cantidad_copias <= 0:
		return false
	copias += cantidad_copias
	var anterior: int = nivel
	nivel = mini(copias, RunaData.NIVEL_MAXIMO)
	if nivel != anterior:
		nivel_subido.emit(nivel)
	return nivel != anterior


# --- Métricas ---------------------------------------------------------------

func registrar_danyo(cantidad: float, es_baja: bool = false) -> void:
	if cantidad > 0.0:
		danyo_ronda += cantidad
		danyo_total_partida += cantidad
	if es_baja:
		bajas_ronda += 1


func reiniciar_metricas_ronda(equipada: bool = false) -> void:
	danyo_ronda = 0.0
	bajas_ronda = 0
	participo_ronda = equipada


# --- Glifos ------------------------------------------------------------------

func puede_recibir_glifo() -> bool:
	return es_activa() and glifos.size() < MAX_GLIFOS


func agregar_glifo(glifo: GlifoMejoraData) -> bool:
	if glifo == null or not puede_recibir_glifo():
		return false
	glifos.append(glifo)
	glifos_cambiados.emit()
	return true


## Al fusionar dos instancias, la que queda hereda los glifos de la otra
## (hasta el máximo; los sobrantes se pierden).
func heredar_glifos(otra: RunaInstancia) -> void:
	for glifo: GlifoMejoraData in otra.glifos:
		if glifos.size() >= MAX_GLIFOS:
			break
		glifos.append(glifo)
	glifos_cambiados.emit()


## Nivel 3 con una evolución asignada (solo ACTIVAS).
func esta_evolucionada() -> bool:
	return es_nivel_maximo() and data.tiene_evolucion()


# --- Valores actuales según nivel ------------------------------------------

func obtener_danyo_actual() -> int:
	return roundi(data.danio_base * pow(RunaData.MULT_DANIO_POR_NIVEL, nivel - 1))


func obtener_cooldown_actual() -> float:
	return data.cooldown * pow(RunaData.MULT_COOLDOWN_POR_NIVEL, nivel - 1)


## MODIFICADOR: 1.0 / 1.5 / 2.0.
func get_factor_modificador() -> float:
	return 1.0 + RunaData.BONUS_MODIFICADOR_POR_NIVEL * (nivel - 1)


# --- Atajos a la plantilla -------------------------------------------------

func get_nombre() -> String:
	return data.get_nombre_para_nivel(nivel)


func get_color() -> Color:
	return data.get_color()


func es_activa() -> bool:
	return data.es_activa()


func es_modificador() -> bool:
	return data.es_modificador()


# --- Combate ---------------------------------------------------------------

## Stats de esta instancia (sin modificadores del anillo todavía).
func crear_estadisticas() -> EstadisticasHechizo:
	var stats: EstadisticasHechizo = data.crear_estadisticas()
	stats.runa = self
	stats.nivel = nivel
	stats.danio_base = obtener_danyo_actual()
	stats.cooldown = obtener_cooldown_actual()
	if esta_evolucionada():
		# Evoluciones "numéricas"; el resto lo leen las escenas de hechizo.
		match data.evolucion:
			RunaData.Evolucion.PERFORACION_TOTAL:
				stats.perforacion = 999
			RunaData.Evolucion.ONDA_DOBLE:
				stats.cantidad_proyectiles += 1
	for glifo: GlifoMejoraData in glifos:
		glifo.aplicar(stats)
	return stats


func aplicar_modificador(stats: EstadisticasHechizo) -> void:
	data.aplicar_modificador(stats, get_factor_modificador())


## Instancia los hechizos pasándoles el nivel (nivel_origen).
func lanzar(origen: Vector2, objetivo: Node2D, stats: EstadisticasHechizo,
		lanzador: GestorDeRunas = null, ranura: int = -1,
		es_replica: bool = false) -> Array[Node2D]:
	return data.lanzar(origen, objetivo, stats, lanzador, ranura, es_replica, nivel)
