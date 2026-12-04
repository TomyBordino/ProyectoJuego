class_name Jefe
extends Enemy
## Jefe de oleada: un Enemy con máquina de estados de 2 fases que se
## alternan cada `duracion_fase` segundos.
##
##   ABANICO:    avanza lento (sin pasar de `distancia_minima`) y dispara
##               abanicos de balas en línea recta (destructibles).
##   INVOCACION: se planta, invoca esbirros y gana un escudo temporal que
##               desaparece al terminar la fase.
##
## La UI no conoce al jefe: Main conecta `barra_actualizada` al HUD.

signal barra_actualizada(vida: int, vida_maxima: int, escudo: float, escudo_maximo: float)
signal fase_cambiada(fase: Fase)

enum Fase { ABANICO, INVOCACION }

@export var duracion_fase: float = 5.0
@export var sacudida_muerte: float = 16.0

@export_group("Fase 1: Abanico")
@export var proyectil_abanico: EnemigoData
@export var proyectiles_por_abanico: int = 7
@export_range(10.0, 180.0, 5.0, "suffix:°") var angulo_abanico: float = 70.0
@export var intervalo_abanico: float = 1.2
## No se acerca más que esto al Núcleo (nunca lo toca).
@export var distancia_minima: float = 150.0

@export_group("Fase 2: Invocación")
@export var esbirro: EnemigoData
@export var cantidad_esbirros: int = 4
## Escudo temporal = vida máxima × esta fracción.
@export_range(0.0, 2.0, 0.05) var escudo_por_fase: float = 0.25

var _fase: Fase = Fase.ABANICO
var _tiempo_fase: float = 0.0
var _cooldown_abanico: float = 0.0


func _ready() -> void:
	super()
	_tiempo_fase = duracion_fase
	_cooldown_abanico = intervalo_abanico * 0.5
	_health.health_changed.connect(func(_actual: int, _maxima: int) -> void: _emitir_barra())
	_emitir_barra()


func get_fase() -> Fase:
	return _fase


func recibir_danio(danio: Danio) -> void:
	super(danio)
	_emitir_barra() # El escudo pudo cambiar aunque la vida no.


# --- Máquina de estados ------------------------------------------------------

func _actualizar_comportamiento(delta: float) -> void:
	_tiempo_fase -= delta
	if _tiempo_fase <= 0.0:
		_cambiar_fase(Fase.INVOCACION if _fase == Fase.ABANICO else Fase.ABANICO)

	match _fase:
		Fase.ABANICO:
			_mover_hacia_objetivo(delta, distancia_minima)
			_cooldown_abanico -= delta * _estados.get_multiplicador_velocidad()
			if _cooldown_abanico <= 0.0:
				_cooldown_abanico = intervalo_abanico
				_disparar_abanico()
		Fase.INVOCACION:
			pass # Plantado: el escudo y los esbirros hacen el trabajo.


func _cambiar_fase(nueva: Fase) -> void:
	_fase = nueva
	_tiempo_fase = duracion_fase
	match nueva:
		Fase.ABANICO:
			_escudo = 0.0 # El escudo era temporal.
			_cooldown_abanico = intervalo_abanico * 0.5
		Fase.INVOCACION:
			_invocar_esbirros()
			_escudo_maximo = _health.max_health * escudo_por_fase
			_escudo = _escudo_maximo
	queue_redraw()
	_emitir_barra()
	fase_cambiada.emit(nueva)


func _disparar_abanico() -> void:
	if proyectil_abanico == null:
		return
	var base: Vector2 = global_position.direction_to(_target.global_position)
	var paso: float = deg_to_rad(angulo_abanico) / maxf(proyectiles_por_abanico - 1, 1)
	var inicio: float = -deg_to_rad(angulo_abanico) * 0.5
	for i: int in proyectiles_por_abanico:
		var direccion: Vector2 = base.rotated(inicio + paso * i)
		var origen: Vector2 = global_position + direccion * (data.radio + proyectil_abanico.radio + 4.0)
		invocacion_solicitada.emit(proyectil_abanico, origen, direccion)


func _invocar_esbirros() -> void:
	if esbirro == null:
		return
	for i: int in cantidad_esbirros:
		var angulo: float = TAU * i / cantidad_esbirros
		var origen: Vector2 = global_position + Vector2.from_angle(angulo) * (data.radio + 24.0)
		invocacion_solicitada.emit(esbirro, origen, Vector2.ZERO)


func _emitir_barra() -> void:
	barra_actualizada.emit(_health.current_health, _health.max_health, _escudo, _escudo_maximo)


# --- Ciclo de vida / visual --------------------------------------------------

func _die(killed_by_player: bool) -> void:
	if not _dying and killed_by_player:
		Efectos.sacudir_camara(self, sacudida_muerte, 0.5)
		JuiceManager.hit_stop() # Congelación de impacto: muerte del Jefe.
	super(killed_by_player)


func _draw() -> void:
	super()
	aplicar_transform_cuerpo() # La corona sigue el paso del cuerpo.
	# Corona: anillo exterior + marcas que indican la fase actual.
	var color_fase: Color = Color(1.0, 0.35, 0.7) if _fase == Fase.ABANICO else Color(0.6, 0.8, 1.0)
	draw_arc(Vector2.ZERO, data.radio - 6.0, 0.0, TAU, 40, color_fase, 3.0)
	for i: int in 6:
		var direccion: Vector2 = Vector2.from_angle(TAU * i / 6.0)
		draw_line(direccion * (data.radio - 12.0), direccion * (data.radio - 2.0), color_fase, 3.0)
	draw_set_transform(Vector2.ZERO)
