class_name Danio
extends RefCounted
## Paquete de daño: cuánto, de qué elemento, desde qué dirección y con
## cuánto empuje. Permite escudos frontales, estados y reacciones sin que el
## proyectil conozca ninguna de esas reglas.

const SIN_ELEMENTO: int = -1

var cantidad: int = 0
var elemento: int = SIN_ELEMENTO ## Valor de RunaData.Elemento o SIN_ELEMENTO.
var direccion: Vector2 = Vector2.ZERO ## Hacia dónde viajaba el golpe. ZERO = sin dirección.
var empuje: float = 0.0
## true para daño derivado (reacciones, quemadura): no aplica estados ni
## dispara nuevas reacciones, así se evitan cadenas infinitas.
var es_reaccion: bool = false
var es_critico: bool = false
## Runa que originó el golpe (para el medidor de daño de la tienda).
## null = sin dueño (pulso del Núcleo, reliquias, enemigos...).
var fuente: RunaInstancia = null


static func crear(p_cantidad: int, p_elemento: int = SIN_ELEMENTO,
		p_direccion: Vector2 = Vector2.ZERO, p_empuje: float = 0.0) -> Danio:
	var danio := Danio.new()
	danio.cantidad = p_cantidad
	danio.elemento = p_elemento
	danio.direccion = p_direccion
	danio.empuje = p_empuje
	return danio


static func reaccion(p_cantidad: int, p_elemento: int = SIN_ELEMENTO) -> Danio:
	var danio := crear(p_cantidad, p_elemento)
	danio.es_reaccion = true
	return danio


## Fuego, Hielo y Rayo son elementales. Arcano es energía pura (neutral).
func es_elemental() -> bool:
	return elemento in [RunaData.Elemento.FUEGO, RunaData.Elemento.HIELO, RunaData.Elemento.RAYO]
