class_name RunaData
extends Resource
## Datos de una Runa (hechizo equipable en una ranura del Núcleo).
##
## Es SOLO datos + comportamiento de lanzamiento: no guarda estado de partida
## (el cooldown restante vive en GestorDeRunas), así un mismo .tres puede
## estar equipado en varias ranuras sin interferencias.
##
## Para crear hechizos con comportamiento distinto (abanico, área, cadena...)
## hereda de esta clase y sobrescribe `lanzar()`.

enum Elemento { FUEGO, HIELO, RAYO }

@export_group("Información")
@export var nombre: String = "Runa"
@export_multiline var descripcion: String = ""
@export var icono: Texture2D

@export_group("Estadísticas")
## Precio en la tienda entre oleadas.
@export var costo: int = 0
## Segundos entre lanzamientos.
@export_range(0.05, 30.0, 0.05, "suffix:s") var cooldown: float = 1.0
@export var danio_base: int = 10
@export var elemento: Elemento = Elemento.FUEGO

@export_group("Hechizo")
@export var escena_proyectil: PackedScene
@export var velocidad_proyectil: float = 450.0


## Punto de extensión para mejoras/modificadores futuros.
func calcular_danio() -> int:
	return danio_base


func get_color() -> Color:
	match elemento:
		Elemento.FUEGO:
			return Color(1.0, 0.45, 0.1)
		Elemento.HIELO:
			return Color(0.55, 0.9, 1.0)
		Elemento.RAYO:
			return Color(1.0, 0.95, 0.3)
	return Color.WHITE


func get_nombre_elemento() -> String:
	return Elemento.keys()[elemento].capitalize()


## Crea los nodos del hechizo (sin agregarlos al árbol) y los devuelve.
## GestorDeRunas se encarga de entregarlos a la escena mediante señal.
func lanzar(origen: Vector2, objetivo: Node2D) -> Array[Node2D]:
	var creados: Array[Node2D] = []
	if escena_proyectil == null:
		push_warning("La runa '%s' no tiene escena_proyectil asignada." % nombre)
		return creados

	var proyectil := escena_proyectil.instantiate() as Projectile
	var direccion: Vector2 = origen.direction_to(objetivo.global_position)
	proyectil.setup(origen, direccion, velocidad_proyectil, calcular_danio(), get_color())
	creados.append(proyectil)
	return creados
