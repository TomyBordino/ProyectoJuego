class_name MejoraPermanenteData
extends Resource
## Una mejora del Santuario Arcano. El nivel comprado vive en SaveManager;
## este recurso solo define costo, tope y valor por nivel.

## Clave en save_data.json. No cambiarla una vez publicada (rompe guardados).
@export var id: StringName = &""
@export var nombre: String = "Mejora"
@export_multiline var descripcion: String = ""
@export var nivel_maximo: int = 5
@export var costo_base: int = 20
## Costo del nivel N = costo_base × crecimiento_costo^N.
@export var crecimiento_costo: float = 1.5
@export var valor_por_nivel: float = 1.0
## Formato del valor total para la UI, p. ej. "+%d vida" o "+%d%% ofertas".
@export var formato_valor: String = "+%d"
## La UI muestra valor × escala_visual (0.08 → "8" con formato "%d%%").
@export var escala_visual: float = 1.0


func get_costo(nivel_actual: int) -> int:
	if nivel_actual >= nivel_maximo:
		return -1
	return roundi(costo_base * pow(crecimiento_costo, nivel_actual))


func get_valor(nivel: int) -> float:
	return valor_por_nivel * clampi(nivel, 0, nivel_maximo)


func describir_valor(nivel: int) -> String:
	return formato_valor % roundi(get_valor(nivel) * escala_visual)
