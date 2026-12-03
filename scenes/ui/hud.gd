class_name HUD
extends CanvasLayer
## Interfaz pasiva: solo expone métodos para mostrar datos. No conoce al
## Núcleo ni a los enemigos; Main conecta las señales.

@onready var _health_bar: ProgressBar = $TopLeft/HealthBar
@onready var _health_label: Label = $TopLeft/HealthLabel
@onready var _kills_label: Label = $TopLeft/KillsLabel
@onready var _game_over_label: Label = $GameOverLabel


func _ready() -> void:
	_game_over_label.hide()


func update_health(current: int, maximum: int) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	_health_label.text = "Núcleo: %d / %d" % [current, maximum]


func update_kills(kills: int) -> void:
	_kills_label.text = "Enemigos destruidos: %d" % kills


func show_game_over() -> void:
	_game_over_label.show()
