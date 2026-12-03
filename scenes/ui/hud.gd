class_name HUD
extends CanvasLayer
## Interfaz pasiva: solo expone métodos para mostrar datos. No conoce al
## Núcleo ni a los enemigos; Main conecta las señales.

@onready var _health_bar: ProgressBar = $TopLeft/HealthBar
@onready var _health_label: Label = $TopLeft/HealthLabel
@onready var _oleada_label: Label = $TopLeft/OleadaLabel
@onready var _esencia_label: Label = $TopLeft/EsenciaLabel
@onready var _kills_label: Label = $TopLeft/KillsLabel
@onready var _game_over_label: Label = $GameOverLabel

var _oleada: int = 0
var _segundos: int = 0
var _eliminados: int = 0
var _objetivo: int = 0


func _ready() -> void:
	_game_over_label.hide()


func update_health(current: int, maximum: int) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	_health_label.text = "Núcleo: %d / %d" % [current, maximum]


func update_kills(kills: int) -> void:
	_kills_label.text = "Enemigos destruidos: %d" % kills


func update_esencia(esencia: int) -> void:
	_esencia_label.text = "Esencia: %d" % esencia


func update_oleada(numero: int) -> void:
	_oleada = numero
	_refrescar_oleada()


func update_tiempo(segundos_restantes: int) -> void:
	_segundos = segundos_restantes
	_refrescar_oleada()


func update_progreso(eliminados: int, objetivo: int) -> void:
	_eliminados = eliminados
	_objetivo = objetivo
	_refrescar_oleada()


func show_game_over(oleada_alcanzada: int = 0, fragmentos_ganados: int = 0) -> void:
	_game_over_label.text = ("EL NÚCLEO HA CAÍDO\n"
			+ "Oleada alcanzada: %d   ·   +%d Fragmentos Arcanos\n\n" % [oleada_alcanzada, fragmentos_ganados]
			+ "Enter: reintentar   ·   Esc: menú principal")
	_game_over_label.show()


func _refrescar_oleada() -> void:
	_oleada_label.text = "Oleada %d  ·  %d:%02d  ·  %d/%d" % [
		_oleada, floori(_segundos / 60.0), _segundos % 60, _eliminados, _objetivo]
