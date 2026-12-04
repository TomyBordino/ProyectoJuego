class_name MejoraPermanenteData
extends Resource
## Una mejora del Santuario Arcano. El nivel comprado vive en SaveManager;
## este recurso solo define costo, tope y valor por nivel.

## Clave en save_data.json. No cambiarla una vez publicada (rompe guardados).
@export var id: StringName = &""
@export var nombre: String = "Mejora"
@export_multiline var descripcion: String = ""
## 0 = sin tope (escalado infinito, estilo incremental).
@export var nivel_maximo: int = 5
@export var costo_base: int = 20
## Costo del nivel N = round(costo_base × crecimiento_costo^N).
@export var crecimiento_costo: float = 1.25
@export var valor_por_nivel: float = 1.0
## Formato del valor total para la UI, p. ej. "+%d vida" o "+%d%% ofertas".
@export var formato_valor: String = "+%d"
## La UI muestra valor × escala_visual (0.08 → "8" con formato "%d%%").
@export var escala_visual: float = 1.0


func es_infinita() -> bool:
	return nivel_maximo <= 0


## Nivel válido para un guardado (no negativo y, si hay tope, sin pasarlo).
func limitar_nivel(nivel: int) -> int:
	return maxi(nivel, 0) if es_infinita() else clampi(nivel, 0, nivel_maximo)


## -1 si ya está al máximo.
func get_costo(nivel_actual: int) -> int:
	if not es_infinita() and nivel_actual >= nivel_maximo:
		return -1
	return roundi(costo_base * pow(crecimiento_costo, nivel_actual))


func get_valor(nivel: int) -> float:
	return valor_por_nivel * limitar_nivel(nivel)


## "Nv 3/5" o "Nv 7" (sin tope).
func describir_nivel(nivel: int) -> String:
	return "Nv %d" % nivel if es_infinita() else "Nv %d/%d" % [nivel, nivel_maximo]


func describir_valor(nivel: int) -> String:
	return formato_valor % roundi(get_valor(nivel) * escala_visual)
