class_name SinergiaManager
extends Node
## Sinergias Elementales: cuenta las runas ACTIVAS equipadas de cada
## elemento y activa bonos a las 2 y 4 piezas.
##
##   FUEGO  2: Quemadura +50% de daño.
##          4: los enemigos que mueren quemándose EXPLOTAN (daño de Fuego en área).
##   HIELO  2: Escarcha dura +50%.
##          4: golpear con Hielo a un enemigo ya congelado lo PETRIFICA (inmóvil 1.5 s).
##   RAYO   2: +1 salto/rebote para runas de Rayo.
##          4: runas de Rayo +35% probabilidad de crítico y críticos x2.5.
##   ARCANO 2: runas Arcanas +20% de daño y +1 perforación.
##          4: cada 8 s TODAS las runas activas disparan a la vez (gratis).
##
## Los bonos de estadísticas (Rayo, Arcano 2) los aplica GestorDeRunas al
## recalcular; los de estado (Fuego, Hielo) los consultan EstadosComponent y
## Enemy con SinergiaManager.activa(). `SinergiaManager.actual` apunta a la
## partida en curso (null fuera de ella = sin bonos).

signal sinergias_actualizadas(conteos: Dictionary)
## Arcano 4: progreso de la próxima descarga (0..1).
signal descarga_arcana_progreso(progreso: float)

const UMBRALES: Array[int] = [2, 4]
const PIEZAS_MAXIMAS: int = 4
const ELEMENTOS: Array[RunaData.Elemento] = [RunaData.Elemento.FUEGO,
		RunaData.Elemento.HIELO, RunaData.Elemento.RAYO, RunaData.Elemento.ARCANO]

static var actual: SinergiaManager = null

@export var gestor: GestorDeRunas
@export var intervalo_descarga_arcana: float = 8.0

## {RunaData.Elemento: cantidad de runas ACTIVAS equipadas}.
var conteos: Dictionary = {}
var _tiempo_descarga: float = 0.0


func _enter_tree() -> void:
	actual = self


func _exit_tree() -> void:
	if actual == self:
		actual = null


func _ready() -> void:
	for elemento: RunaData.Elemento in ELEMENTOS:
		conteos[elemento] = 0
	if gestor != null:
		gestor.estadisticas_recalculadas.connect(_on_estadisticas_recalculadas)
		_on_estadisticas_recalculadas()


func _process(delta: float) -> void:
	if not tiene(RunaData.Elemento.ARCANO, 4) or gestor == null:
		return
	_tiempo_descarga += delta
	descarga_arcana_progreso.emit(clampf(_tiempo_descarga / intervalo_descarga_arcana, 0.0, 1.0))
	if _tiempo_descarga >= intervalo_descarga_arcana and gestor.lanzar_todas():
		_tiempo_descarga = 0.0 # Si no había a quién disparar, espera cargada.
		var onda := EfectoExplosion.new()
		onda.configurar(gestor.global_position, 110.0,
				RunaData.color_de_elemento(RunaData.Elemento.ARCANO), 0.35)
		Efectos.agregar(self, onda)


# --- Consultas -----------------------------------------------------------------

func get_conteo(elemento: RunaData.Elemento) -> int:
	return int(conteos.get(elemento, 0))


func tiene(elemento: RunaData.Elemento, piezas: int) -> bool:
	return get_conteo(elemento) >= piezas


## Atajo estático: false fuera de una partida.
static func activa(elemento: RunaData.Elemento, piezas: int) -> bool:
	return actual != null and actual.tiene(elemento, piezas)


static func contar(runas: Array[RunaInstancia]) -> Dictionary:
	var resultado: Dictionary = {}
	for elemento: RunaData.Elemento in ELEMENTOS:
		resultado[elemento] = 0
	for runa: RunaInstancia in runas:
		if runa != null and runa.es_activa():
			resultado[runa.data.elemento] = int(resultado[runa.data.elemento]) + 1
	return resultado


## Bonos de estadísticas de una runa ACTIVA según los conteos del anillo.
## Lo llama GestorDeRunas antes de aplicar modificadores.
static func aplicar_a_stats(stats: EstadisticasHechizo, p_conteos: Dictionary) -> void:
	var piezas: int = int(p_conteos.get(stats.elemento, 0))
	match stats.elemento:
		RunaData.Elemento.RAYO:
			if piezas >= 2:
				stats.rebotes += 1
			if piezas >= 4:
				stats.probabilidad_critico += 0.35
				stats.multiplicador_critico = maxf(stats.multiplicador_critico, 2.5)
		RunaData.Elemento.ARCANO:
			if piezas >= 2:
				stats.multiplicador_danio += 0.2
				stats.perforacion += 1


static func descripcion(elemento: RunaData.Elemento, piezas: int) -> String:
	match elemento:
		RunaData.Elemento.FUEGO:
			return "Quemadura +50% daño" if piezas == 2 \
					else "Morir quemado provoca una explosión"
		RunaData.Elemento.HIELO:
			return "Escarcha dura +50%" if piezas == 2 \
					else "Hielo sobre congelado: Petrifica 1.5 s"
		RunaData.Elemento.RAYO:
			return "+1 salto en runas de Rayo" if piezas == 2 \
					else "Rayo: +35% crítico, críticos x2.5"
		RunaData.Elemento.ARCANO:
			return "Arcano +20% daño, +1 perforación" if piezas == 2 \
					else "Cada 8 s todas las runas disparan"
	return ""


# --- Interno ---------------------------------------------------------------

func _on_estadisticas_recalculadas() -> void:
	var nuevos: Dictionary = contar(gestor.get_runas_equipadas())
	if nuevos == conteos:
		return
	conteos = nuevos
	if not tiene(RunaData.Elemento.ARCANO, 4):
		_tiempo_descarga = 0.0
		descarga_arcana_progreso.emit(0.0)
	sinergias_actualizadas.emit(conteos)
