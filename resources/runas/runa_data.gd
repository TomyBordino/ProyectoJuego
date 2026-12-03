@tool
class_name RunaData
extends Resource
## Runa equipable en el anillo del Núcleo. Hay dos tipos:
##
## - ACTIVA: lanza un hechizo cada `cooldown` segundos. La FORMA del hechizo
##   la define `escena_proyectil` (proyectil, rayo encadenado, onda, orbe...):
##   cualquier escena cuyo nodo raíz implemente `preparar(ContextoHechizo)`.
## - MODIFICADOR: no dispara; potencia a la runa ACTIVA que tiene a su
##   izquierda en el anillo (la ranura anterior, sentido antihorario).
##
## Es solo datos + comportamiento: no guarda estado de partida, así un mismo
## .tres puede equiparse en varias ranuras. Es @tool solo para que el
## Inspector muestre únicamente los campos del tipo elegido.

enum TipoRuna { ACTIVA, MODIFICADOR }
enum Elemento { FUEGO, HIELO, RAYO, ARCANO }

const _PROPIEDADES_ACTIVA: Array = [
	"elemento", "cooldown", "danio_base", "cantidad_proyectiles", "rebotes",
	"perforacion", "velocidad_proyectil", "angulo_entre_proyectiles", "alcance",
	"empuje", "escena_proyectil", "probabilidad_critico", "multiplicador_critico",
	"bonus_critico_vs_afectados",
]
const _PROPIEDADES_MODIFICADOR: Array = [
	"bonus_proyectiles", "bonus_danio_porcentaje", "bonus_rebotes",
	"bonus_cooldown_porcentaje", "bonus_danio_vs_afectados", "probabilidad_eco",
	"costo_vida_por_disparo",
]

@export var tipo: TipoRuna = TipoRuna.ACTIVA:
	set(valor):
		tipo = valor
		notify_property_list_changed()

@export_group("Información")
@export var nombre: String = "Runa"
@export_multiline var descripcion: String = ""
@export var icono: Texture2D
## Precio en la tienda entre oleadas.
@export var costo: int = 0

@export_group("Activa")
@export var elemento: Elemento = Elemento.FUEGO
@export_range(0.05, 30.0, 0.05, "suffix:s") var cooldown: float = 1.0
@export var danio_base: int = 10
@export_range(1, 32) var cantidad_proyectiles: int = 1
## Proyectil: saltos a otro enemigo tras impactar. Rayo: saltos de la cadena.
@export_range(0, 32) var rebotes: int = 0
## Enemigos que atraviesa antes de rebotar o desaparecer.
@export_range(0, 32) var perforacion: int = 0
@export var velocidad_proyectil: float = 450.0
## Separación angular entre proyectiles del abanico.
@export_range(0.0, 90.0, 0.5, "suffix:°") var angulo_entre_proyectiles: float = 15.0
## Distancia máxima al objetivo para disparar (Onda: radio de la onda).
@export var alcance: float = 300.0
@export var empuje: float = 120.0
@export var escena_proyectil: PackedScene
@export_range(0.0, 1.0, 0.01) var probabilidad_critico: float = 0.1
@export var multiplicador_critico: float = 2.0
## Probabilidad de crítico EXTRA contra enemigos con Quemadura o Escarcha.
@export_range(0.0, 1.0, 0.01) var bonus_critico_vs_afectados: float = 0.0

@export_group("Modificador")
@export var bonus_proyectiles: int = 0
## 0.25 = +25% de daño. Los porcentajes de varios modificadores se suman.
@export_range(-1.0, 5.0, 0.05) var bonus_danio_porcentaje: float = 0.0
@export var bonus_rebotes: int = 0
## -0.2 = -20% de recarga.
@export_range(-0.9, 2.0, 0.05) var bonus_cooldown_porcentaje: float = 0.0
## Daño extra contra enemigos con Quemadura o Escarcha.
@export_range(0.0, 5.0, 0.05) var bonus_danio_vs_afectados: float = 0.0
## Probabilidad de lanzar una réplica gratuita al impactar.
@export_range(0.0, 1.0, 0.01) var probabilidad_eco: float = 0.0
## Vida del Núcleo que cuesta cada disparo (no puede matarlo).
@export var costo_vida_por_disparo: int = 0


func es_activa() -> bool:
	return tipo == TipoRuna.ACTIVA


func es_modificador() -> bool:
	return tipo == TipoRuna.MODIFICADOR


## Paleta fija por elemento: el jugador identifica cada hechizo de un vistazo.
static func color_de_elemento(valor: Elemento) -> Color:
	match valor:
		Elemento.FUEGO:
			return Color(1.0, 0.5, 0.1) # Naranja
		Elemento.HIELO:
			return Color(0.5, 0.75, 1.0) # Azul claro
		Elemento.RAYO:
			return Color(1.0, 0.95, 0.35) # Amarillo
		Elemento.ARCANO:
			return Color(0.7, 0.35, 1.0) # Violeta
	return Color.WHITE


func get_color() -> Color:
	if es_modificador():
		return Color(0.85, 0.85, 0.95)
	return color_de_elemento(elemento)


func get_nombre_elemento() -> String:
	return String(Elemento.keys()[elemento]).capitalize()


# --- ACTIVA ----------------------------------------------------------------

## Estadísticas base, antes de modificadores. Solo para runas ACTIVA.
func crear_estadisticas() -> EstadisticasHechizo:
	var stats := EstadisticasHechizo.new()
	stats.elemento = elemento
	stats.color = get_color()
	stats.cooldown = cooldown
	stats.danio_base = danio_base
	stats.cantidad_proyectiles = cantidad_proyectiles
	stats.rebotes = rebotes
	stats.perforacion = perforacion
	stats.velocidad_proyectil = velocidad_proyectil
	stats.angulo_entre_proyectiles = angulo_entre_proyectiles
	stats.alcance = alcance
	stats.empuje = empuje
	stats.probabilidad_critico = probabilidad_critico
	stats.multiplicador_critico = multiplicador_critico
	stats.bonus_critico_vs_afectados = bonus_critico_vs_afectados
	return stats


## Instancia el hechizo (una vez por proyectil del abanico) SIN agregarlo al
## árbol. Cada instancia recibe su ContextoHechizo vía `preparar()`.
func lanzar(origen: Vector2, objetivo: Node2D, stats: EstadisticasHechizo,
		lanzador: GestorDeRunas = null, ranura: int = -1,
		es_replica: bool = false) -> Array[Node2D]:
	var creados: Array[Node2D] = []
	if escena_proyectil == null:
		push_warning("La runa '%s' no tiene escena_proyectil asignada." % nombre)
		return creados

	var direccion_base: Vector2 = origen.direction_to(objetivo.global_position)
	var paso: float = deg_to_rad(stats.angulo_entre_proyectiles)
	var angulo_inicial: float = -paso * (stats.cantidad_proyectiles - 1) * 0.5

	for i: int in stats.cantidad_proyectiles:
		var contexto := ContextoHechizo.new()
		contexto.origen = origen
		contexto.direccion = direccion_base.rotated(angulo_inicial + paso * i)
		contexto.objetivo = objetivo
		contexto.stats = stats
		contexto.indice = i
		contexto.total = stats.cantidad_proyectiles
		contexto.lanzador = lanzador
		contexto.ranura = ranura
		contexto.es_replica = es_replica

		var hechizo := escena_proyectil.instantiate() as Node2D
		if not hechizo.has_method(&"preparar"):
			push_error("La escena de '%s' no implementa preparar(ContextoHechizo)." % nombre)
			hechizo.free()
			continue
		hechizo.call(&"preparar", contexto)
		creados.append(hechizo)
	return creados


# --- MODIFICADOR -----------------------------------------------------------

## Aplica los bonus de esta runa sobre las estadísticas de una ACTIVA.
func aplicar_modificador(stats: EstadisticasHechizo) -> void:
	stats.cantidad_proyectiles = maxi(stats.cantidad_proyectiles + bonus_proyectiles, 1)
	stats.multiplicador_danio += bonus_danio_porcentaje
	stats.rebotes = maxi(stats.rebotes + bonus_rebotes, 0)
	stats.multiplicador_cooldown += bonus_cooldown_porcentaje
	stats.bonus_danio_vs_afectados += bonus_danio_vs_afectados
	stats.probabilidad_eco = clampf(stats.probabilidad_eco + probabilidad_eco, 0.0, 1.0)
	stats.costo_vida_por_disparo += costo_vida_por_disparo
	stats.modificadores_aplicados.append(self)


# --- Editor ----------------------------------------------------------------

## Oculta en el Inspector los campos que no corresponden al tipo elegido
## (se siguen guardando en el .tres).
func _validate_property(property: Dictionary) -> void:
	var nombre_propiedad: String = property.name
	var ocultar: bool = (
		(es_activa() and nombre_propiedad in _PROPIEDADES_MODIFICADOR)
		or (es_modificador() and nombre_propiedad in _PROPIEDADES_ACTIVA)
	)
	if ocultar:
		property.usage = PROPERTY_USAGE_NO_EDITOR
