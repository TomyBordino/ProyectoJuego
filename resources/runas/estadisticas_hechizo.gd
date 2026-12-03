class_name EstadisticasHechizo
extends RefCounted
## Estadísticas FINALES de una runa ACTIVA después de aplicarle los
## modificadores de su cadena. Las crea GestorDeRunas cada vez que cambia
## el anillo; el .tres original nunca se modifica.

var elemento: RunaData.Elemento = RunaData.Elemento.FUEGO
var nivel: int = 1
## Runa (instancia) que generó estas stats: atribuye el daño en el medidor.
var runa: RunaInstancia = null
## Evolución de la plantilla. Solo está ACTIVA si `nivel` es 3.
var evolucion: RunaData.Evolucion = RunaData.Evolucion.NINGUNA
var color: Color = Color.WHITE
var cooldown: float = 1.0
var danio_base: int = 10
## Los bonus de % se SUMAN entre sí (+25% y +25% = x1.5), no se multiplican.
var multiplicador_danio: float = 1.0
var cantidad_proyectiles: int = 1
var rebotes: int = 0
var perforacion: int = 0
var velocidad_proyectil: float = 450.0
var angulo_entre_proyectiles: float = 15.0
var alcance: float = 300.0
var empuje: float = 120.0
var probabilidad_critico: float = 0.1
var multiplicador_critico: float = 2.0

## Condicionales: solo contra enemigos con Quemadura o Escarcha.
var bonus_critico_vs_afectados: float = 0.0
var bonus_danio_vs_afectados: float = 0.0

## -20% + -20% = x0.6. Nunca baja de x0.2.
var multiplicador_cooldown: float = 1.0
## Estadísticas globales del Núcleo (Poder Arcano / Celeridad). Se
## MULTIPLICAN sobre el resultado anterior, no se suman a los modificadores.
var multiplicador_global_danio: float = 1.0
var multiplicador_global_cooldown: float = 1.0
var probabilidad_eco: float = 0.0
var costo_vida_por_disparo: int = 0

var modificadores_aplicados: Array[RunaData] = []


func get_danio() -> int:
	return maxi(roundi(danio_base * multiplicador_danio * multiplicador_global_danio), 1)


func tiene_evolucion(valor: RunaData.Evolucion) -> bool:
	return nivel >= RunaData.NIVEL_MAXIMO and evolucion == valor


func get_cooldown() -> float:
	return maxf(cooldown * maxf(multiplicador_cooldown, 0.2) * multiplicador_global_cooldown, 0.05)


## Construye el Danio de un impacto concreto: resuelve crítico y bonus
## condicionales según el estado del enemigo golpeado.
func crear_danio(enemigo: Enemy, direccion: Vector2) -> Danio:
	var afectado: bool = enemigo.tiene_estado_alterado()
	var multiplicador: float = 1.0 + (bonus_danio_vs_afectados if afectado else 0.0)
	var prob_critico: float = probabilidad_critico \
			+ (bonus_critico_vs_afectados if afectado else 0.0)
	var critico: bool = randf() < prob_critico
	# Reliquia Filo de Escarcha: contra congelados, siempre crítico.
	if enemigo.esta_congelado() and EstadoPartida.hay_reliquia(ReliquiaData.Efecto.GOLPE_GLACIAL):
		critico = true
	if critico:
		multiplicador *= multiplicador_critico

	var danio := Danio.crear(maxi(roundi(get_danio() * multiplicador), 1), elemento,
			direccion, empuje)
	danio.es_critico = critico
	danio.fuente = runa
	return danio
