class_name HUD
extends CanvasLayer
## Interfaz pasiva: solo expone métodos para mostrar datos. No conoce al
## Núcleo ni a los enemigos; Main conecta las señales.

var _texto_vida: String = ""
var _texto_escudo: String = ""

@onready var _health_bar: ProgressBar = $MargenSuperior/TopLeft/HealthBar
@onready var _health_label: Label = $MargenSuperior/TopLeft/HealthLabel
@onready var _oleada_label: Label = $MargenSuperior/TopLeft/OleadaLabel
@onready var _esencia_label: Label = $MargenSuperior/TopLeft/EsenciaLabel
@onready var _kills_label: Label = $MargenSuperior/TopLeft/KillsLabel
@onready var _game_over_label: Label = $GameOverLabel
@onready var _reliquias_label: Label = $MargenSuperior/TopLeft/ReliquiasLabel
@onready var _barra_jefe: Control = $BarraJefe
@onready var _nombre_jefe: Label = $BarraJefe/NombreJefe
@onready var _vida_jefe: ProgressBar = $BarraJefe/VidaJefe
@onready var _escudo_jefe: ProgressBar = $BarraJefe/EscudoJefe

var _oleada: int = 0
var _segundos: int = 0
var _eliminados: int = 0
var _objetivo: int = 0


func _ready() -> void:
	_game_over_label.hide()
	_barra_jefe.hide()
	update_reliquias(PackedStringArray())


func update_health(current: int, maximum: int) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	_texto_vida = "Núcleo: %d / %d" % [current, maximum]
	_health_label.text = _texto_vida + _texto_escudo


## Escudo del Núcleo: se agrega al texto de vida ("+20 escudo").
func update_escudo(actual: int, maximo: int) -> void:
	_texto_escudo = "" if maximo <= 0 else "  ·  Escudo %d/%d" % [actual, maximo]
	_health_label.text = _texto_vida + _texto_escudo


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


# --- Jefe ------------------------------------------------------------------

func mostrar_barra_jefe(nombre: String) -> void:
	_nombre_jefe.text = nombre
	_escudo_jefe.hide()
	_barra_jefe.show()


func actualizar_barra_jefe(vida: int, vida_maxima: int, escudo: float, escudo_maximo: float) -> void:
	_vida_jefe.max_value = vida_maxima
	_vida_jefe.value = vida
	_escudo_jefe.visible = escudo > 0.0
	if escudo_maximo > 0.0:
		_escudo_jefe.max_value = escudo_maximo
		_escudo_jefe.value = escudo


func ocultar_barra_jefe() -> void:
	_barra_jefe.hide()


func update_reliquias(nombres: PackedStringArray) -> void:
	_reliquias_label.visible = not nombres.is_empty()
	_reliquias_label.text = "Reliquias: " + ", ".join(nombres)


func show_game_over(oleada_alcanzada: int = 0, fragmentos_ganados: int = 0) -> void:
	_game_over_label.text = ("EL NÚCLEO HA CAÍDO\n"
			+ "Oleada alcanzada: %d   ·   +%d Fragmentos Arcanos\n\n" % [oleada_alcanzada, fragmentos_ganados]
			+ "Enter: reintentar   ·   Esc: menú principal")
	_game_over_label.show()


func _refrescar_oleada() -> void:
	if _segundos < 0: # Oleada de jefe: sin límite de tiempo.
		_oleada_label.text = "Oleada %d  ·  ¡JEFE!" % _oleada
		return
	_oleada_label.text = "Oleada %d  ·  %d:%02d  ·  %d/%d" % [
		_oleada, floori(_segundos / 60.0), _segundos % 60, _eliminados, _objetivo]
