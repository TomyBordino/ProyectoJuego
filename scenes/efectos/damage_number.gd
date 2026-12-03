class_name DamageNumber
extends Node2D
## Número de daño flotante: sube con easing y se desvanece (Tween).
## Configurar con configurar() ANTES de agregarlo al árbol.

enum Tipo { NORMAL, CRITICO, REACCION, QUEMADURA, ESCUDO }


@export var distancia_subida: float = 36.0
@export var duracion: float = 0.7

var _cantidad: int = 0
var _tipo: Tipo = Tipo.NORMAL

@onready var _label: Label = $Label


func configurar(posicion: Vector2, cantidad: int, tipo: Tipo = Tipo.NORMAL) -> void:
	position = posicion + Vector2(randf_range(-8.0, 8.0), 0.0)
	_cantidad = cantidad
	_tipo = tipo


func _ready() -> void:
	var estilo: Dictionary = estilo_de(_tipo)
	var destacado: bool = estilo["destacado"]

	_label.text = str(_cantidad) + ("!" if _tipo == Tipo.CRITICO else "")
	_label.add_theme_color_override(&"font_color", estilo["color"])
	_label.add_theme_font_size_override(&"font_size", estilo["tamanio"])

	var subida: float = distancia_subida * (1.4 if destacado else 1.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, ^"position:y", position.y - subida, duracion) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, ^"modulate:a", 0.0, duracion * 0.45).set_delay(duracion * 0.55)
	if destacado:
		scale = Vector2(1.7, 1.7)
		tween.tween_property(self, ^"scale", Vector2.ONE, 0.25) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(queue_free)


## Color, tamaño de fuente y si el número "salta" (críticos y reacciones).
static func estilo_de(tipo: Tipo) -> Dictionary:
	match tipo:
		Tipo.CRITICO:
			return {"color": Color(1.0, 0.85, 0.15), "tamanio": 26, "destacado": true}
		Tipo.REACCION:
			return {"color": Color(0.55, 0.95, 1.0), "tamanio": 28, "destacado": true}
		Tipo.QUEMADURA:
			return {"color": Color(1.0, 0.55, 0.15), "tamanio": 13, "destacado": false}
		Tipo.ESCUDO:
			return {"color": Color(0.7, 0.8, 0.95), "tamanio": 14, "destacado": false}
	return {"color": Color(1.0, 1.0, 1.0), "tamanio": 16, "destacado": false}
