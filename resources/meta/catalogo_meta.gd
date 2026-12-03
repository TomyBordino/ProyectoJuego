class_name CatalogoMeta
extends Resource
## Fuente única de verdad de la meta-progresión: qué núcleos y qué mejoras
## existen. SaveManager valida el guardado contra este catálogo.

@export var nucleos: Array[NucleoData] = []
@export var mejoras: Array[MejoraPermanenteData] = []


func get_nucleo(id: StringName) -> NucleoData:
	for nucleo: NucleoData in nucleos:
		if nucleo.id == id:
			return nucleo
	return null


func get_mejora(id: StringName) -> MejoraPermanenteData:
	for mejora: MejoraPermanenteData in mejoras:
		if mejora.id == id:
			return mejora
	return null
