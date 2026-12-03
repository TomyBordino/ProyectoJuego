class_name EstrellasNivel
extends Control
## Fila de estrellas (Bronce/Plata/Oro) para tarjetas de runa.

var nivel: int = 1:
	set(valor):
		nivel = clampi(valor, 1, RunaData.NIVEL_MAXIMO)
		queue_redraw()

var tamanio: float = 7.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(tamanio * 2.2 * RunaData.NIVEL_MAXIMO, tamanio * 2.0)


func _draw() -> void:
	NivelRunaUI.dibujar_estrellas(self, Vector2(custom_minimum_size.x, 0.0), nivel, tamanio)
