extends Node
## Autoload "JuiceManager": claridad visual y peso de impacto.
##
##   JuiceManager.hit_stop()                          # 0.045 s a time_scale 0.05
##   JuiceManager.actualizar_legibilidad_proyectiles(contenedor)  # cada frame
##
## hit_stop: baja Engine.time_scale y lo restaura con un SceneTreeTimer que
## procesa siempre (también en pausa) e ignora el time_scale, así nunca queda
## trabado en cámara lenta. Si llegan varios seguidos, solo el último
## restaura (contador de "token"), y un enfriamiento corto evita que muchas
## reacciones encadenadas hagan tartamudear el juego.

signal hit_stop_iniciado(duracion: float)
signal hit_stop_terminado

## Desactivable (menú de opciones / accesibilidad).
var hit_stop_habilitado: bool = true
## Tiempo real mínimo entre el FIN de un hit-stop y el inicio del siguiente.
var enfriamiento_hit_stop: float = 0.2

## Legibilidad: [cantidad mínima, opacidad]. Se evalúan de mayor a menor.
var umbral_alto: int = 45
var opacidad_alta: float = 0.45
var umbral_medio: int = 25
var opacidad_media: float = 0.70
## Suavizado del fundido (más alto = más rápido).
var velocidad_fundido: float = 6.0
var legibilidad_habilitada: bool = true

var _token_hit_stop: int = 0
var _bloqueado_hasta_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func hit_stop(duracion: float = 0.045, escala_tiempo: float = 0.05) -> void:
	if not hit_stop_habilitado or duracion <= 0.0:
		return
	var ahora: int = Time.get_ticks_msec()
	if ahora < _bloqueado_hasta_ms:
		return
	_bloqueado_hasta_ms = ahora + roundi((duracion + enfriamiento_hit_stop) * 1000.0)
	_token_hit_stop += 1
	var token: int = _token_hit_stop
	Engine.time_scale = escala_tiempo
	hit_stop_iniciado.emit(duracion)
	# process_always = true, process_in_physics = false, ignore_time_scale = true
	var timer: SceneTreeTimer = get_tree().create_timer(duracion, true, false, true)
	timer.timeout.connect(_terminar_hit_stop.bind(token))


func esta_en_hit_stop() -> bool:
	return not is_equal_approx(Engine.time_scale, 1.0)


func _terminar_hit_stop(token: int) -> void:
	if token != _token_hit_stop:
		return # Un hit-stop posterior se encarga de restaurar.
	Engine.time_scale = 1.0
	hit_stop_terminado.emit()


## Llamar cada frame con el contenedor de proyectiles ALIADOS. Las balas
## enemigas viven en otro contenedor, así que nunca se atenúan.
func actualizar_legibilidad_proyectiles(contenedor_proyectiles: Node) -> void:
	var lienzo := contenedor_proyectiles as CanvasItem
	if lienzo == null:
		return
	var cantidad: int = contenedor_proyectiles.get_child_count()
	var objetivo: float = 1.0
	if legibilidad_habilitada:
		if cantidad > umbral_alto:
			objetivo = opacidad_alta
		elif cantidad > umbral_medio:
			objetivo = opacidad_media
	# Delta real: el fundido no se congela durante un hit-stop.
	var delta: float = get_process_delta_time() / maxf(Engine.time_scale, 0.01)
	lienzo.modulate.a = lerpf(lienzo.modulate.a, objetivo,
			clampf(velocidad_fundido * delta, 0.0, 1.0))


func _exit_tree() -> void:
	Engine.time_scale = 1.0 # Nunca dejar el juego en cámara lenta.
