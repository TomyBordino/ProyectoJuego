extends Node
## Autoload "HitStop": congelación de impacto global.
##
##   HitStop.hit_stop()            # 0.04 s a time_scale 0.05
##   HitStop.hit_stop(0.08, 0.0)   # más largo y totalmente congelado
##
## Baja Engine.time_scale y lo devuelve a 1.0 midiendo tiempo REAL (no el
## escalado), así siempre termina. Solo para golpes que merecen peso: muerte
## de un Jefe o reacciones elementales masivas. Un enfriamiento corto evita
## que muchas reacciones seguidas hagan que el juego "tartamudee".

## Desactivable (p. ej. desde un menú de opciones o accesibilidad).
var habilitado: bool = true
## Tiempo real mínimo entre dos hit-stops.
var enfriamiento: float = 0.25

var _fin_ms: int = 0
var _bloqueado_hasta_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # También durante la pausa.
	set_process(false)


func hit_stop(duracion: float = 0.04, escala_tiempo: float = 0.05) -> void:
	if not habilitado or duracion <= 0.0:
		return
	var ahora: int = Time.get_ticks_msec()
	if ahora < _bloqueado_hasta_ms:
		return
	_fin_ms = ahora + roundi(duracion * 1000.0)
	_bloqueado_hasta_ms = _fin_ms + roundi(enfriamiento * 1000.0)
	Engine.time_scale = escala_tiempo
	set_process(true)


func esta_activo() -> bool:
	return is_processing()


func _process(_delta: float) -> void:
	if Time.get_ticks_msec() >= _fin_ms:
		_restaurar()


func _restaurar() -> void:
	Engine.time_scale = 1.0
	set_process(false)


func _exit_tree() -> void:
	Engine.time_scale = 1.0 # Nunca dejar el juego en cámara lenta.
