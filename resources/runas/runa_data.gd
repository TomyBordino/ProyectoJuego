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
## RunaData es la PLANTILLA inmutable (el .tres del catálogo). Lo que el
## jugador tiene equipado o en la reserva son objetos RunaInstancia, que
## apuntan a una RunaData y guardan el estado de partida (nivel, copias):
##   - Nivel 2: +60% de daño y -10% de recarga (MODIFICADOR: bonus x1.5).
##   - Nivel 3 (Evolución): otro escalón de lo mismo y, en las ACTIVAS,
##     desbloquea `evolucion` y pasa a llamarse `nombre_evolucion`.
## Dos runas son la misma si comparten `id`.
##
## Es @tool solo para que el Inspector muestre únicamente los campos del
## tipo elegido.

enum TipoRuna { ACTIVA, MODIFICADOR }
enum Elemento { FUEGO, HIELO, RAYO, ARCANO }
## Propiedad especial que desbloquea una ACTIVA al llegar a Nivel 3.
enum Evolucion {
	NINGUNA,
	CHARCO_LAVA, ## Cada impacto deja un charco que quema (Chispa Ígnea).
	CADENA_DOBLE, ## El rayo alcanza al doble de enemigos (Arco Voltaico).
	NOVA_GLACIAL, ## Cada impacto congela a los enemigos cercanos (Fragmento Glacial).
	PERFORACION_TOTAL, ## Atraviesa a todos los enemigos (Lanza Prismática).
	ONDA_DOBLE, ## Emite una onda extra (Pulso Arcano).
	COLAPSO, ## Al desaparecer implosiona con daño en área (Orbe Gravitatorio).
}

const NIVEL_MAXIMO: int = 3
## Por cada nivel por encima del 1 (se componen: Nv.3 = x1.6 x1.6).
const MULT_DANIO_POR_NIVEL: float = 1.6
const MULT_COOLDOWN_POR_NIVEL: float = 0.9
## MODIFICADOR: sus bonus se multiplican por 1 + 0.5 por nivel extra.
const BONUS_MODIFICADOR_POR_NIVEL: float = 0.5

const _PROPIEDADES_ACTIVA: Array = [
	"elemento", "cooldown", "danio_base", "cantidad_proyectiles", "rebotes",
	"perforacion", "velocidad_proyectil", "angulo_entre_proyectiles", "alcance",
	"empuje", "escena_proyectil", "probabilidad_critico", "multiplicador_critico",
	"bonus_critico_vs_afectados", "evolucion", "nombre_evolucion",
	"descripcion_evolucion",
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
## Identificador único y estable (p. ej. "chispa_ignea"). Es lo que se
## compara para fusionar: dos runas con el mismo id son copias.
@export var id: String = ""
@export var nombre: String = "Runa"
@export_multiline var descripcion: String = ""
@export var icono: Texture2D
## Precio en la tienda entre oleadas (de una copia Nivel 1).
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
## Propiedad especial al llegar a Nivel 3.
@export var evolucion: Evolucion = Evolucion.NINGUNA
## Nombre de la runa evolucionada (Nv.3), p. ej. "Corazón Volcánico".
## Vacío = conserva `nombre`.
@export var nombre_evolucion: String = ""
## Texto para la UI, p. ej. "Cada impacto deja un charco de lava".
@export var descripcion_evolucion: String = ""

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


## Id para fusionar. Si un .tres no lo define, usa el nombre del archivo.
func get_id() -> String:
	if not id.is_empty():
		return id
	if not resource_path.is_empty():
		return resource_path.get_file().get_basename()
	return nombre.to_snake_case()


func tiene_evolucion() -> bool:
	return es_activa() and evolucion != Evolucion.NINGUNA


## Nombre a mostrar según el nivel: en Nv.3 usa `nombre_evolucion`.
func get_nombre_para_nivel(nivel: int) -> String:
	if nivel >= NIVEL_MAXIMO and tiene_evolucion() and not nombre_evolucion.is_empty():
		return nombre_evolucion
	return nombre


# --- ACTIVA ----------------------------------------------------------------

## Estadísticas base de la plantilla. RunaInstancia las ajusta por nivel
## (daño, recarga y evolución) antes de aplicar modificadores.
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
	stats.evolucion = evolucion
	return stats


## Instancia el hechizo (una vez por proyectil del abanico) SIN agregarlo al
## árbol. Cada instancia recibe su ContextoHechizo vía `preparar()`.
## `nivel_origen` se pasa al contexto y, si la escena lo declara, a su
## propiedad `nivel_origen` (los proyectiles activan su evolución en Nv.3).
func lanzar(origen: Vector2, objetivo: Node2D, stats: EstadisticasHechizo,
		lanzador: GestorDeRunas = null, ranura: int = -1,
		es_replica: bool = false, nivel_origen: int = 1) -> Array[Node2D]:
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
		contexto.nivel_origen = nivel_origen

		var hechizo := escena_proyectil.instantiate() as Node2D
		if not hechizo.has_method(&"preparar"):
			push_error("La escena de '%s' no implementa preparar(ContextoHechizo)." % nombre)
			hechizo.free()
			continue
		if &"nivel_origen" in hechizo:
			hechizo.set(&"nivel_origen", nivel_origen)
		hechizo.call(&"preparar", contexto)
		creados.append(hechizo)
	return creados


# --- MODIFICADOR -----------------------------------------------------------

## Aplica los bonus de esta runa sobre las estadísticas de una ACTIVA.
## `factor` escala los bonus con el nivel de la instancia (x1 / x1.5 / x2);
## el costo de vida no, así mejorar Núcleo Inestable es pura ganancia.
func aplicar_modificador(stats: EstadisticasHechizo, factor: float = 1.0) -> void:
	stats.cantidad_proyectiles = maxi(stats.cantidad_proyectiles
			+ roundi(bonus_proyectiles * factor), 1)
	stats.multiplicador_danio += bonus_danio_porcentaje * factor
	stats.rebotes = maxi(stats.rebotes + roundi(bonus_rebotes * factor), 0)
	stats.multiplicador_cooldown += bonus_cooldown_porcentaje * factor
	stats.bonus_danio_vs_afectados += bonus_danio_vs_afectados * factor
	stats.probabilidad_eco = clampf(stats.probabilidad_eco + probabilidad_eco * factor, 0.0, 1.0)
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
