class_name EstadisticasHechizo
extends RefCounted
## Estadísticas FINALES de una runa ACTIVA después de aplicarle los
## modificadores de su cadena. Las crea GestorDeRunas cada vez que cambia
## el anillo; el .tres original nunca se modifica.

var elemento: RunaData.Elemento = RunaData.Elemento.FUEGO
var color: Color = Color.WHITE
var cooldown: float = 1.0
var danio_base: int = 10
## Los bonus de % se SUMAN entre sí (+25% y +25% = x1.5), no se multiplican.
var multiplicador_danio: float = 1.0
var cantidad_proyectiles: int = 1
var rebotes: int = 0
var velocidad_proyectil: float = 450.0
var angulo_entre_proyectiles: float = 15.0
var probabilidad_critico: float = 0.1
var multiplicador_critico: float = 2.0
var modificadores_aplicados: Array[RunaData] = []


func get_danio() -> int:
	return maxi(roundi(danio_base * multiplicador_danio), 1)
