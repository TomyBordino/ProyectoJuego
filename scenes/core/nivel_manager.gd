class_name NivelManager
extends Node
## Niveles del Núcleo DURANTE la partida (capa "incremental" in-run).
##
## - ganar_xp(): llena la barra; al llegar a `xp_siguiente_nivel` sube de
##   nivel (puede subir varios de una), aplica el bono pasivo (+4% Poder
##   Arcano, +2% Celeridad), da 1 Punto de Maestría y emite
##   `nucleo_subio_nivel`.
## - Umbral: floor(25 * nivel ^ 1.35)  ->  25, 63, 110, 162, 220, 282...
## - Maestría: 4 ramas sin tope que se compran con puntos (en la tienda).
##   Potencia/Frecuencia/Precisión se vuelcan en NucleoStats, así
##   GestorDeRunas las recibe por el mismo camino que Poder Arcano y
##   Celeridad (señal `cambiadas` -> recalcula todas las runas).
##   Cosecha multiplica la XP y la Esencia (la consulta Main / los orbes).
## Hijo de Core; lo configura Main (stats + multiplicador de XP del meta).

signal xp_cambiada(actual: float, siguiente: float)
signal nucleo_subio_nivel(nuevo_nivel: int)
signal puntos_cambiados(puntos: int)
signal maestria_cambiada(rama: Rama, nivel: int)

enum Rama { POTENCIA, FRECUENCIA, PRECISION, COSECHA }

const XP_BASE: float = 25.0
const EXPONENTE_XP: float = 1.35

@export_group("Bono pasivo por nivel")
@export var poder_por_nivel: float = 0.04
@export var celeridad_por_nivel: float = 0.02

@export_group("Sonido de orbes")
## El "tic" de cada orbe sube de tono a medida que se llena la barra.
@export var tono_minimo: float = 0.9
@export var tono_maximo: float = 2.0
@export var volumen_tic_db: float = -14.0
## Mínimo entre tics (con 30 orbes juntos no satura).
@export var intervalo_minimo_tic: float = 0.035

@export_group("Maestría (por nivel de rama)")
@export var potencia_por_nivel: float = 0.05
@export var frecuencia_por_nivel: float = 0.025
@export var prob_critico_por_nivel: float = 0.015
@export var danio_critico_por_nivel: float = 0.10
@export var cosecha_por_nivel: float = 0.08

var nivel_actual: int = 1
var xp_actual: float = 0.0
var xp_siguiente_nivel: float = XP_BASE
var puntos_maestria: int = 0
## XP total de la partida (alimenta el nivel de cuenta al terminar).
var xp_total_partida: float = 0.0
## Meta-progresión "multiplicador_xp" (+5% por nivel). Lo fija Main.
var multiplicador_xp_meta: float = 0.0

var _estadisticas: NucleoStats
var _sonido_tic: AudioStreamPlayer
var _sonido_nivel: AudioStreamPlayer
var _ultimo_tic_ms: int = 0
static var _stream_tic: AudioStreamWAV
var _niveles_rama: Dictionary = {
	Rama.POTENCIA: 0, Rama.FRECUENCIA: 0, Rama.PRECISION: 0, Rama.COSECHA: 0,
}


func _ready() -> void:
	_sonido_tic = AudioStreamPlayer.new()
	_sonido_tic.stream = get_stream_tic()
	_sonido_tic.volume_db = volumen_tic_db
	_sonido_tic.max_polyphony = 6
	add_child(_sonido_tic)
	_sonido_nivel = AudioStreamPlayer.new()
	_sonido_nivel.stream = NivelRunaUI.get_sonido_fusion() # Arpegio ascendente.
	_sonido_nivel.volume_db = -6.0
	add_child(_sonido_nivel)


func configurar(estadisticas: NucleoStats, bonus_xp_meta: float) -> void:
	_estadisticas = estadisticas
	multiplicador_xp_meta = bonus_xp_meta
	xp_siguiente_nivel = calcular_umbral(nivel_actual)
	xp_cambiada.emit(xp_actual, xp_siguiente_nivel)
	puntos_cambiados.emit(puntos_maestria)


static func calcular_umbral(nivel: int) -> float:
	return floorf(XP_BASE * pow(float(nivel), EXPONENTE_XP))


## XP "cruda" del enemigo -> XP real (meta + Cosecha).
func get_multiplicador_xp() -> float:
	return 1.0 + multiplicador_xp_meta + get_bonus_cosecha()


## Esencia extra por Cosecha (+8% por nivel).
func get_multiplicador_esencia() -> float:
	return 1.0 + get_bonus_cosecha()


func get_bonus_cosecha() -> float:
	return cosecha_por_nivel * get_nivel_rama(Rama.COSECHA)


## Progreso de la barra (0..1): el sonido de los orbes sube de tono con esto.
func get_progreso() -> float:
	return clampf(xp_actual / maxf(xp_siguiente_nivel, 1.0), 0.0, 1.0)


## Un orbe llegó al Núcleo: "tic" con tono según el llenado y XP.
func absorber_orbe(cantidad: float) -> void:
	var ahora: int = Time.get_ticks_msec()
	if ahora - _ultimo_tic_ms >= roundi(intervalo_minimo_tic * 1000.0):
		_ultimo_tic_ms = ahora
		_sonido_tic.pitch_scale = lerpf(tono_minimo, tono_maximo, get_progreso())
		_sonido_tic.play()
	ganar_xp(cantidad)


## `cantidad` ya multiplicada (los orbes la calculan al nacer).
func ganar_xp(cantidad: float) -> void:
	if cantidad <= 0.0:
		return
	xp_actual += cantidad
	xp_total_partida += cantidad
	while xp_actual >= xp_siguiente_nivel:
		xp_actual -= xp_siguiente_nivel
		_subir_nivel()
	xp_cambiada.emit(xp_actual, xp_siguiente_nivel)


func _subir_nivel() -> void:
	nivel_actual += 1
	xp_siguiente_nivel = calcular_umbral(nivel_actual)
	puntos_maestria += 1
	if _estadisticas != null:
		_estadisticas.aplicar_bono(NucleoStats.Estadistica.PODER_ARCANO, poder_por_nivel)
		_estadisticas.aplicar_bono(NucleoStats.Estadistica.CELERIDAD, celeridad_por_nivel)
	puntos_cambiados.emit(puntos_maestria)
	if _sonido_nivel != null:
		_sonido_nivel.play()
	nucleo_subio_nivel.emit(nivel_actual)


# --- Maestría ----------------------------------------------------------------

func get_nivel_rama(rama: Rama) -> int:
	return int(_niveles_rama.get(rama, 0))


## Gasta 1 punto en la rama. Las ramas no tienen tope (escalado infinito).
func comprar_rama(rama: Rama) -> bool:
	if puntos_maestria <= 0:
		return false
	puntos_maestria -= 1
	_niveles_rama[rama] = get_nivel_rama(rama) + 1
	if _estadisticas != null:
		match rama:
			Rama.POTENCIA:
				_estadisticas.aplicar_bono(NucleoStats.Estadistica.PODER_ARCANO, potencia_por_nivel)
			Rama.FRECUENCIA:
				_estadisticas.aplicar_bono(NucleoStats.Estadistica.CELERIDAD, frecuencia_por_nivel)
			Rama.PRECISION:
				_estadisticas.aplicar_bono_critico(prob_critico_por_nivel, danio_critico_por_nivel)
	puntos_cambiados.emit(puntos_maestria)
	maestria_cambiada.emit(rama, get_nivel_rama(rama))
	return true


static func nombre_rama(rama: Rama) -> String:
	match rama:
		Rama.POTENCIA:
			return "Potencia"
		Rama.FRECUENCIA:
			return "Frecuencia"
		Rama.PRECISION:
			return "Precisión"
		Rama.COSECHA:
			return "Cosecha"
	return "?"


## Bono TOTAL de la rama en su nivel actual, para la UI.
func describir_rama(rama: Rama) -> String:
	var nivel: int = get_nivel_rama(rama)
	match rama:
		Rama.POTENCIA:
			return "+%d%% daño" % roundi(potencia_por_nivel * nivel * 100.0)
		Rama.FRECUENCIA:
			return "-%.1f%% recarga" % (frecuencia_por_nivel * nivel * 100.0)
		Rama.PRECISION:
			return "+%.1f%% crít · +%d%% daño crít" % [prob_critico_por_nivel * nivel * 100.0,
					roundi(danio_critico_por_nivel * nivel * 100.0)]
		Rama.COSECHA:
			return "+%d%% XP y Esencia" % roundi(cosecha_por_nivel * nivel * 100.0)
	return ""


static func color_rama(rama: Rama) -> Color:
	match rama:
		Rama.POTENCIA:
			return Color(1.0, 0.45, 0.35)
		Rama.FRECUENCIA:
			return Color(0.45, 0.85, 1.0)
		Rama.PRECISION:
			return Color(1.0, 0.9, 0.4)
		Rama.COSECHA:
			return Color(0.5, 1.0, 0.55)
	return Color.WHITE


## "Tic" corto y agudo (seno a 1320 Hz con caída rápida), sintetizado una vez.
static func get_stream_tic() -> AudioStreamWAV:
	if _stream_tic != null:
		return _stream_tic
	const MIX_RATE: int = 44100
	const DURACION: float = 0.07
	var total: int = int(DURACION * MIX_RATE)
	var datos := PackedByteArray()
	datos.resize(total * 2)
	for i: int in total:
		var t: float = float(i) / MIX_RATE
		var envolvente: float = exp(-t * 55.0) * minf(t * 400.0, 1.0)
		var muestra: float = (sin(TAU * 1320.0 * t) + 0.25 * sin(TAU * 2640.0 * t)) * envolvente
		datos.encode_s16(i * 2, int(clampf(muestra * 0.5, -1.0, 1.0) * 32767.0))
	_stream_tic = AudioStreamWAV.new()
	_stream_tic.format = AudioStreamWAV.FORMAT_16_BITS
	_stream_tic.mix_rate = MIX_RATE
	_stream_tic.stereo = false
	_stream_tic.data = datos
	return _stream_tic
