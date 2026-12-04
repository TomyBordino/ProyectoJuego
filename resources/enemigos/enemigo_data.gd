class_name EnemigoData
extends Resource
## Arquetipo de enemigo. Una sola escena (enemy.tscn) + distintos .tres:
## agregar un enemigo nuevo es crear un recurso, sin tocar código.

enum Comportamiento {
	PERSEGUIR, ## Va directo al Núcleo.
	A_DISTANCIA, ## Se detiene a `distancia_preferida` y ataca/invoca.
	LINEA_RECTA, ## Avanza en una dirección fija (balas en abanico del Jefe).
}

## Silueta procedural (cuando no hay sprite). El "frente" apunta al Núcleo.
enum Forma {
	ORBE, ## Círculo brillante (balas enemigas).
	ROMBO, ## Esbirro.
	DARDO, ## Enjambre: punta de flecha veloz.
	HEXAGONO, ## Coloso: caparazón con grietas de energía.
	TORRETA, ## Tirador: rombo con cañón y lente.
	CENTINELA, ## Escudado: bloque cuadrado.
	INVOCADOR, ## Pentágono con orbes que giran.
	OCTOGONO, ## Jefes.
}

@export_group("Identidad")
@export var nombre: String = "Enemigo"
@export var color: Color = Color(0.9, 0.2, 0.2)
@export var radio: float = 14.0
@export var forma: Forma = Forma.ORBE

@export_group("Sprite")
## Textura del arquetipo asignada en el Inspector (tiene prioridad).
@export var textura_sprite: Texture2D
## Alternativa por ruta: se carga solo si el archivo existe, así el .tres no
## se rompe mientras el PNG no esté. Sin ninguna de las dos, forma procedural.
@export_file("*.png") var ruta_sprite: String = ""
## Escala fija del Sprite2D (p. ej. 0.25, 0.25). (0, 0) = automática según
## `tamano_sprite_relativo`, que sirve para cualquier resolución de PNG.
@export var escala_sprite: Vector2 = Vector2.ZERO
## Ancho en pantalla = diámetro de colisión × este factor (modo automático).
@export var tamano_sprite_relativo: float = 1.6
## Vista 3/4: el sprite nunca rota, solo se voltea (flip_h) según hacia
## dónde avanza. Marcar si el dibujo original mira a la IZQUIERDA.
@export var sprite_mira_izquierda: bool = false
## Desplazamiento vertical del sprite (negativo = más arriba) para que los
## "pies" queden sobre el origen del enemigo (lo que usa el Y-sort).
@export var desplazamiento_sprite_y: float = 0.0

@export_group("Estadísticas")
@export var vida_base: int = 20
@export var velocidad: float = 80.0
@export var danio_contacto: int = 10
@export var recompensa_esencia: int = 3
## XP del Núcleo al morir a manos del jugador (según su tier). 0 = nada
## (balas enemigas). Se entrega con orbes que vuelan al Núcleo.
@export var xp_otorgada: float = 0.0
## 0 = sale despedido con cada golpe, 1 = inamovible.
@export_range(0.0, 1.0, 0.05) var resistencia_empuje: float = 0.0
## false para proyectiles enemigos: no suman al objetivo de la oleada.
@export var cuenta_para_oleada: bool = true

@export_group("Aparición")
@export var oleada_minima: int = 1
@export var peso_base: float = 1.0
## Cuánto sube (o baja) su probabilidad por cada oleada desde la mínima.
@export var peso_por_oleada: float = 0.0
## Fracción de la cuota del nivel que ocupa este arquetipo desde su
## `oleada_minima` (0.2 = 20%). El arquetipo base rellena el resto.
@export_range(0.0, 1.0, 0.05) var proporcion_en_nivel: float = 0.0
@export var tamanio_grupo: int = 1
@export var dispersion_grupo: float = 40.0

@export_group("Ataque a distancia")
@export var comportamiento: Comportamiento = Comportamiento.PERSEGUIR
@export var distancia_preferida: float = 240.0
@export_range(0.2, 20.0, 0.1, "suffix:s") var intervalo_ataque: float = 2.5
## Qué genera al atacar: un proyectil enemigo (Tirador) o minions (Invocador).
@export var invocacion: EnemigoData
@export var cantidad_por_ataque: int = 1

@export_group("Escudo")
## 0 = sin escudo. Escala con la vida de la oleada.
@export var escudo_maximo: int = 0
## true: solo cubre golpes de frente (los rebotes lo esquivan).
## false: absorbe desde cualquier dirección.
@export var escudo_frontal: bool = true
@export_range(10.0, 360.0, 5.0, "suffix:°") var angulo_escudo: float = 140.0
## El daño elemental (Fuego/Hielo/Rayo) rompe el escudo este múltiplo más rápido.
@export var multiplicador_elemental_escudo: float = 2.5


func get_peso_para_oleada(numero_oleada: int) -> float:
	if numero_oleada < oleada_minima:
		return 0.0
	return maxf(peso_base + peso_por_oleada * (numero_oleada - oleada_minima), 0.0)


func es_a_distancia() -> bool:
	return comportamiento == Comportamiento.A_DISTANCIA


func tiene_escudo() -> bool:
	return escudo_maximo > 0


## Textura del arquetipo o null si no hay (o el PNG todavía no se importó).
func cargar_sprite() -> Texture2D:
	if textura_sprite != null:
		return textura_sprite
	if ruta_sprite.is_empty() or not ResourceLoader.exists(ruta_sprite):
		return null
	return load(ruta_sprite) as Texture2D
