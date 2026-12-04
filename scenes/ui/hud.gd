class_name HUD
extends CanvasLayer
## Interfaz pasiva: solo expone métodos para mostrar datos. No conoce al
## Núcleo ni a los enemigos; Main conecta las señales.

var _texto_vida: String = ""
var _texto_escudo: String = ""

@onready var _health_bar: ProgressBar = $MargenSuperior/TopLeft/HealthBar
@onready var _health_label: Label = $MargenSuperior/TopLeft/HealthLabel
@onready var _xp_bar: ProgressBar = $MargenSuperior/TopLeft/XPBar
@onready var _nivel_label: Label = $MargenSuperior/TopLeft/FilaNivel/NivelLabel
@onready var _xp_label: Label = $MargenSuperior/TopLeft/FilaNivel/XPLabel
@onready var _puntos_badge: Label = $MargenSuperior/TopLeft/FilaNivel/PuntosBadge
@onready var _oleada_label: Label = $MargenSuperior/TopLeft/OleadaLabel
@onready var _nivel_progreso: ProgressBar = $MargenSuperior/TopLeft/NivelProgreso
@onready var _esencia_label: Label = $MargenSuperior/TopLeft/EsenciaLabel
@onready var _kills_label: Label = $MargenSuperior/TopLeft/KillsLabel
@onready var _game_over_label: Label = $GameOverLabel
@onready var _reliquias_label: Label = $MargenSuperior/TopLeft/ReliquiasLabel
@onready var _barra_jefe: Control = $BarraJefe
@onready var _nombre_jefe: Label = $BarraJefe/NombreJefe
@onready var _vida_jefe: ProgressBar = $BarraJefe/VidaJefe
@onready var _escudo_jefe: ProgressBar = $BarraJefe/EscudoJefe

var _tween_xp: Tween
var _tween_nivel: Tween
var _nivel_combate: int = 1
var _eliminados: int = 0
var _total: int = 0


func _ready() -> void:
	_game_over_label.hide()
	_barra_jefe.hide()
	update_reliquias(PackedStringArray())


func update_health(current: int, maximum: int) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	_texto_vida = "Núcleo: %d / %d" % [current, maximum]
	_health_label.text = _texto_vida + _texto_escudo


## Barra de XP del Núcleo (sube suave: se ve "cargarse" con cada orbe).
func update_xp(actual: float, siguiente: float) -> void:
	if not is_equal_approx(_xp_bar.max_value, siguiente):
		_xp_bar.max_value = siguiente # Subió de nivel: la barra arranca de nuevo.
		_xp_bar.value = 0.0
	if _tween_xp != null and _tween_xp.is_valid():
		_tween_xp.kill()
	_tween_xp = create_tween()
	_tween_xp.tween_property(_xp_bar, ^"value", actual, 0.12)
	_xp_label.text = "%d / %d XP" % [floori(actual), roundi(siguiente)]


## "Núcleo Nv. X" + badge dorado si hay Puntos de Maestría sin gastar.
func update_nivel(nivel: int, puntos: int) -> void:
	_nivel_label.text = "Núcleo Nv. %d" % nivel
	_puntos_badge.visible = puntos > 0
	_puntos_badge.text = "+%d pto%s" % [puntos, "" if puntos == 1 else "s"]


## Escudo del Núcleo: se agrega al texto de vida ("+20 escudo").
func update_escudo(actual: int, maximo: int) -> void:
	_texto_escudo = "" if maximo <= 0 else "  ·  Escudo %d/%d" % [actual, maximo]
	_health_label.text = _texto_vida + _texto_escudo


func update_kills(kills: int) -> void:
	_kills_label.text = "Enemigos destruidos: %d" % kills


func update_esencia(esencia: int) -> void:
	_esencia_label.text = "Esencia: %d" % esencia


## Nuevo nivel de combate: la barra de progreso arranca vacía.
func update_nivel_combate(nivel: int, total_enemigos: int) -> void:
	_nivel_combate = nivel
	_eliminados = 0
	_total = total_enemigos
	if _tween_nivel != null and _tween_nivel.is_valid():
		_tween_nivel.kill()
	_nivel_progreso.max_value = maxi(total_enemigos, 1)
	_nivel_progreso.value = 0.0
	_refrescar_nivel()


## "Nivel X  •  Enemigos: eliminados / total" + barra que avanza suave.
func update_progreso_nivel(eliminados: int, total: int) -> void:
	_eliminados = eliminados
	_total = total
	_nivel_progreso.max_value = maxi(total, 1)
	if _tween_nivel != null and _tween_nivel.is_valid():
		_tween_nivel.kill()
	_tween_nivel = create_tween()
	_tween_nivel.tween_property(_nivel_progreso, ^"value", float(eliminados), 0.15)
	_refrescar_nivel()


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


func show_game_over(nivel_alcanzado: int = 0, fragmentos_ganados: int = 0,
		nivel_cuenta: int = 1, niveles_subidos: int = 0, xp_cuenta: float = 0.0) -> void:
	var cuenta: String = "Cuenta Nv. %d   ·   +%d XP" % [nivel_cuenta, roundi(xp_cuenta)]
	if niveles_subidos > 0:
		cuenta += "   ·   ¡%d nivel%s de cuenta!" % [niveles_subidos,
				"" if niveles_subidos == 1 else "es"]
	_game_over_label.text = ("EL NÚCLEO HA CAÍDO\n"
			+ "Nivel alcanzado: %d   ·   +%d Fragmentos Arcanos\n" % [nivel_alcanzado, fragmentos_ganados]
			+ cuenta + "\n\n"
			+ "Enter: reintentar   ·   Esc: menú principal")
	_game_over_label.show()


func _refrescar_nivel() -> void:
	_oleada_label.text = "Nivel %d  •  Enemigos: %d / %d" % [_nivel_combate, _eliminados, _total]
