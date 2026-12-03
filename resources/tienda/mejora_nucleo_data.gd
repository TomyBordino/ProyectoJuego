class_name MejoraNucleoData
extends Resource
## Mejora de estadística del Núcleo que se vende en la tienda. El bono y el
## precio reales dependen de la rareza con que salga la oferta
## (ItemTienda.Rareza): Común x1, Rara x1.75, Épica x2.75.

@export var id: String = ""
@export var nombre: String = "Mejora"
@export var estadistica: NucleoStats.Estadistica = NucleoStats.Estadistica.PODER_ARCANO
## Bono en rareza Común (porcentajes como 0.1 = 10%).
@export var valor_base: float = 0.1
## Precio en rareza Común.
@export var costo_base: int = 40


func get_valor(rareza: ItemTienda.Rareza) -> float:
	return valor_base * ItemTienda.multiplicador_bono(rareza)


func describir(rareza: ItemTienda.Rareza) -> String:
	return NucleoStats.describir_bono(estadistica, get_valor(rareza))
