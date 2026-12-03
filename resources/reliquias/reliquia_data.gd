class_name ReliquiaData
extends Resource
## Reliquia de Jefe: efecto pasivo y global que dura toda la partida y
## "rompe" una regla del juego.
##
## Cada efecto lo lee el sistema al que afecta, preguntando a
## EstadoPartida (hay_reliquia / valor_reliquia). Así agregar una reliquia
## nueva con un efecto existente es solo crear un .tres.

enum Efecto {
	RAYO_CONGELA, ## valor = probabilidad de que un golpe de Rayo aplique Escarcha.
	ESENCIA_POR_REACCION, ## valor = Esencia por cada reacción elemental.
	MODIFICADORES_BIDIRECCIONALES, ## Los modificadores potencian izquierda Y derecha.
	INTERES_COMPUESTO, ## valor = % de tu Esencia que ganás al abrir la tienda.
	GOLPE_GLACIAL, ## Golpes contra enemigos congelados: siempre críticos.
	COMBUSTION_CONTAGIOSA, ## Al morir en llamas, contagia su Quemadura.
}

@export var id: StringName = &""
@export var nombre: String = "Reliquia"
@export_multiline var descripcion: String = ""
@export var color: Color = Color(1.0, 0.8, 0.4)
@export var efecto: Efecto = Efecto.RAYO_CONGELA
## Parámetro del efecto (probabilidad, cantidad, porcentaje...). Si hay
## varias reliquias con el mismo efecto, los valores se suman.
@export var valor: float = 0.0
