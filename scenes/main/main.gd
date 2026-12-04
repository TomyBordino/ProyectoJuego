extends Node2D
## Orquestador de la partida: conecta las señales entre sistemas y es dueño
## de los contenedores de enemigos y proyectiles.
##
## Flujo: nivel (cuota fija) → nivel_completado → recompensa (Esencia + XP)
##        → [si fue de Jefe: elegir Reliquia] → tienda → "Siguiente Nivel" → nivel...
## Main usa process_mode = ALWAYS para leer el input de reinicio en pausa;
## los nodos de gameplay usan PAUSABLE.
##
## Meta-progresión: al iniciar lee de SaveManager el núcleo elegido y las
## mejoras permanentes; al perder registra los Fragmentos Arcanos ganados.

@onready var _core: Core = $Entidades/Core
@onready var _spawner: EnemySpawner = $EnemySpawner
@onready var _enemies: Node2D = $Entidades/Enemies
@onready var _projectiles: Node2D = $Projectiles
@onready var _oleadas: GestorDeOleadas = $GestorDeOleadas
@onready var _estado: EstadoPartida = $EstadoPartida
const RUTA_SUELO: String = "res://assets/sprites/arena_floor.png"

## Fracción de Esencia acumulada por Cosecha (3 × 1.08 = 3.24: el 0.24
## no se pierde, se junta hasta completar una unidad).
var _resto_esencia: float = 0.0

@onready var _suelo: Node2D = $Suelo
@onready var _suelo_procedural: ColorRect = $Suelo/Procedural
@onready var _suelo_textura: Sprite2D = $Suelo/Textura
var _suelo_base: Vector2 = Vector2.ZERO

@onready var _hud: HUD = $HUD
@onready var _tienda: TiendaUI = $TiendaUI
@onready var _camara: CamaraPrincipal = $Camara
@onready var _selector_reliquias: SelectorReliquias = $SelectorReliquias

const ESCENA_MENU: String = "res://scenes/menu/menu_principal.tscn"
## Ranuras del anillo sin la mejora "Anillo Expandido".
const RANURAS_BASE: int = 4

@export_group("Suelo")
## false = una sola imagen centrada que cubre la pantalla; true = mosaico.
@export var suelo_en_mosaico: bool = false
@export var margen_suelo: float = 64.0
## Profundidad: el suelo acompaña solo esta fracción del desplazamiento de
## la cámara con el mouse, así parece estar más lejos que el combate.
@export_range(0.0, 1.0, 0.05) var parallax_suelo: float = 0.4

@export_group("Legibilidad")
## Con muchos proyectiles aliados se vuelven semitransparentes (>25: 0.70,
## >45: 0.45) vía JuiceManager. Umbrales y opacidades: en JuiceManager.
@export var atenuar_proyectiles: bool = true

var _kills: int = 0
var _is_game_over: bool = false
var _ultima_oleada_superada: int = 0


func _ready() -> void:
	_configurar_glow()
	_configurar_suelo()
	var centro: Vector2 = get_viewport_rect().size * 0.5
	_core.global_position = centro
	_camara.global_position = centro

	_core.health_changed.connect(_hud.update_health)
	_core.escudo_cambiado.connect(_hud.update_escudo)
	_core.destroyed.connect(_on_core_destroyed)
	_core.danado.connect(_on_core_danado)
	_core.runas.proyectil_creado.connect(_on_projectile_spawned)
	_spawner.enemy_spawned.connect(_on_enemy_spawned)

	_estado.esencia_cambiada.connect(_hud.update_esencia)

	_oleadas.nivel_iniciado.connect(_hud.update_nivel_combate)
	_oleadas.nivel_iniciado.connect(_on_nivel_iniciado_metricas)
	_oleadas.progreso_nivel.connect(_hud.update_progreso_nivel)
	_oleadas.nivel_completado.connect(_on_nivel_completado)

	_aplicar_meta_progresion() # Antes de configurar la tienda: define las ranuras.

	_tienda.configurar(_estado, _core.runas, _core.estadisticas)
	_tienda.configurar_maestria(_core.nivel)
	_core.nivel.xp_cambiada.connect(_hud.update_xp)
	_core.nivel.puntos_cambiados.connect(_on_puntos_maestria_cambiados)
	_core.nivel.nucleo_subio_nivel.connect(_on_puntos_maestria_cambiados)
	_core.nivel.configurar(_core.estadisticas, SaveManager.get_valor_mejora(SaveManager.MEJORA_XP))
	_tienda.siguiente_oleada_presionada.connect(_on_siguiente_oleada_presionada)
	_selector_reliquias.reliquia_elegida.connect(_on_reliquia_elegida)
	_estado.reliquias_cambiadas.connect(_on_reliquias_cambiadas)
	_tienda.cerrar()

	_hud.update_health(_core.health.current_health, _core.health.max_health)
	_hud.update_kills(_kills)
	_hud.update_esencia(_estado.esencia)

	_oleadas.iniciar_siguiente_nivel()


func _process(_delta: float) -> void:
	# Parallax: la cámara se corre `offset_mouse`; el suelo lo acompaña en
	# parte (se ve desplazarse menos que el combate = está "más abajo").
	_suelo.position = _suelo_base + _camara.offset_mouse * parallax_suelo
	JuiceManager.legibilidad_habilitada = atenuar_proyectiles
	JuiceManager.actualizar_legibilidad_proyectiles(_projectiles)


func _aplicar_meta_progresion() -> void:
	var nucleo: NucleoData = SaveManager.get_nucleo_seleccionado()
	var vida_extra: int = roundi(SaveManager.get_valor_mejora(SaveManager.MEJORA_VIDA))
	var ranuras: int = RANURAS_BASE + roundi(SaveManager.get_valor_mejora(SaveManager.MEJORA_RANURAS))
	_core.aplicar_nucleo(nucleo, vida_extra, ranuras)

	_estado.agregar_esencia(roundi(SaveManager.get_valor_mejora(SaveManager.MEJORA_ESENCIA)))
	_tienda.probabilidad_oferta = SaveManager.get_valor_mejora(SaveManager.MEJORA_SUERTE)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_game_over:
		return
	if event.is_action_pressed(&"ui_accept"):
		get_tree().paused = false
		get_tree().reload_current_scene()
	elif event.is_action_pressed(&"ui_cancel"):
		get_tree().paused = false
		get_tree().change_scene_to_file(ESCENA_MENU)


func _on_enemy_spawned(enemy: Enemy) -> void:
	enemy.died.connect(_on_enemy_died)
	var jefe := enemy as Jefe
	if jefe != null: # Conectar ANTES de add_child: el jefe emite su barra en _ready.
		_hud.mostrar_barra_jefe(jefe.data.nombre)
		jefe.barra_actualizada.connect(_hud.actualizar_barra_jefe)
		jefe.died.connect(func(_jefe: Enemy, _por_jugador: bool) -> void: _hud.ocultar_barra_jefe())
	_enemies.add_child(enemy)


func _on_projectile_spawned(projectile: Node2D) -> void:
	_projectiles.add_child(projectile)


func _on_enemy_died(enemy: Enemy, killed_by_player: bool) -> void:
	if not killed_by_player:
		return
	# Cosecha: +8% Esencia por nivel (con arrastre de la parte decimal).
	_resto_esencia += enemy.data.recompensa_esencia * _core.nivel.get_multiplicador_esencia()
	var esencia_entera: int = floori(_resto_esencia)
	_resto_esencia -= esencia_entera
	_estado.agregar_esencia(esencia_entera)
	_soltar_orbes_xp(enemy)
	if enemy.data.cuenta_para_oleada: # Los proyectiles enemigos no suman.
		_kills += 1
		_hud.update_kills(_kills)


## XP por orbes: 1 orbe cada ~4 XP (máx. 6), mitad cian y mitad dorados.
## La XP ya sale multiplicada (meta "Resonancia Arcana" + Cosecha).
func _soltar_orbes_xp(enemy: Enemy) -> void:
	var xp: float = enemy.data.xp_otorgada * _core.nivel.get_multiplicador_xp()
	if xp <= 0.0:
		return
	var cantidad: int = clampi(ceili(enemy.data.xp_otorgada / 4.0), 1, 6)
	for i: int in cantidad:
		var orbe := OrbeXP.new()
		Efectos.agregar(self, orbe)
		var color: Color = OrbeXP.COLOR_DORADO if i % 2 == 1 else OrbeXP.COLOR_CIAN
		orbe.configurar(enemy.global_position, _core, _core.nivel, xp / cantidad, color,
				0.2 + i * 0.03)


## Nivel o puntos cambiaron: el HUD lee ambos del NivelManager.
func _on_puntos_maestria_cambiados(_valor: int) -> void:
	_hud.update_nivel(_core.nivel.nivel_actual, _core.nivel.puntos_maestria)


## Medidor de DPS: cronómetro y métricas desde cero en cada nivel.
func _on_nivel_iniciado_metricas(_nivel: int, _total: int) -> void:
	_core.runas.iniciar_registro_ronda()
	_estado.reiniciar_metricas_reserva()


## Recompensa del nivel: Esencia fija + XP del Núcleo (con meta y Cosecha).
func _on_nivel_completado(nivel: int) -> void:
	_core.runas.finalizar_registro_ronda()
	_estado.agregar_esencia(_oleadas.get_recompensa_esencia())
	_core.nivel.ganar_xp(_oleadas.get_recompensa_xp() * _core.nivel.get_multiplicador_xp())
	_ultima_oleada_superada = nivel
	# Tras un Jefe, primero la Reliquia; si ya no quedan, directo a la tienda.
	if _oleadas.fue_nivel_de_jefe() and _selector_reliquias.abrir(_estado.reliquias):
		_core.set_controles_activos(false)
		return
	_abrir_tienda()


func _abrir_tienda() -> void:
	_core.set_controles_activos(false)
	_estado.aplicar_interes() # Reliquia Cáliz de la Usura (0 si no la tenés).
	_estado.aplicar_interes_meta(SaveManager.get_porcentaje_interes()) # Interés Arcano.
	_hud.hide() # La tienda tiene su propia cabecera (nivel y Esencia).
	_tienda.abrir(_ultima_oleada_superada)


func _on_reliquia_elegida(reliquia: ReliquiaData) -> void:
	_estado.agregar_reliquia(reliquia)
	_selector_reliquias.cerrar()
	_abrir_tienda()


func _on_reliquias_cambiadas() -> void:
	_core.runas.refrescar_estadisticas() # Algunas cambian las reglas del anillo.
	var nombres: PackedStringArray = []
	for reliquia: ReliquiaData in _estado.reliquias:
		nombres.append(reliquia.nombre)
	_hud.update_reliquias(nombres)


func _on_siguiente_oleada_presionada() -> void:
	_tienda.cerrar()
	_hud.show()
	_core.set_controles_activos(true)
	_core.recargar_escudo()
	_oleadas.iniciar_siguiente_nivel()


## Sacudida proporcional al golpe: un Enjambre apenas se nota, un Coloso sí.
func _on_core_danado(cantidad: int) -> void:
	_camara.sacudir_camara(clampf(3.0 + cantidad * 0.4, 3.0, 14.0), 0.25)


func _on_core_destroyed() -> void:
	_camara.sacudir_camara(22.0, 0.7) # La cámara procesa siempre: tiembla en pausa.
	_is_game_over = true
	_core.runas.finalizar_registro_ronda()
	_oleadas.detener()
	var nivel: int = _oleadas.nivel_actual
	var fragmentos: int = SaveManager.registrar_fin_partida(nivel, _core.nivel.xp_total_partida)
	_hud.show_game_over(nivel, fragmentos, SaveManager.nivel_cuenta,
			SaveManager.ultimos_niveles_cuenta, SaveManager.ultima_xp_cuenta)
	get_tree().paused = true


## Glow 2D por código (fuente de verdad; pisa lo que tenga la escena).
## Solo florece lo que supera 1.0: los shaders (HDR 1.3–3.5) y proyectiles
## brillan, la UI (colores <= 1) no. Las CanvasLayer con layer > 0 (HUD,
## tienda, sinergias) quedan por encima de canvas_max_layer.
func _configurar_glow() -> void:
	var mundo := get_node_or_null(^"WorldEnvironment") as WorldEnvironment
	if mundo == null:
		mundo = WorldEnvironment.new()
		mundo.name = &"WorldEnvironment"
		add_child(mundo)
	var entorno: Environment = mundo.environment
	if entorno == null:
		entorno = Environment.new()
		mundo.environment = entorno
	entorno.background_mode = Environment.BG_CANVAS
	entorno.background_canvas_max_layer = 0
	entorno.glow_enabled = true
	entorno.set_glow_level(0, 0.0)
	entorno.set_glow_level(1, 0.6)
	entorno.set_glow_level(2, 1.0)
	entorno.set_glow_level(3, 0.5)
	entorno.set_glow_level(4, 0.25)
	entorno.glow_intensity = 0.8
	entorno.glow_strength = 1.0
	entorno.glow_bloom = 0.0
	entorno.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	entorno.glow_hdr_threshold = 1.0
	entorno.glow_hdr_scale = 2.0
	entorno.glow_hdr_luminance_cap = 12.0


## Suelo de la arena: arena_floor.png si existe (centrado o en mosaico);
## si no, el shader procedural suelo_arena. El nodo Suelo ya trae el
## modulate oscuro (0.55, 0.58, 0.65) para no restarle contraste al combate.
func _configurar_suelo() -> void:
	var pantalla: Vector2 = get_viewport_rect().size
	# Margen extra: el desplazamiento con el mouse y el temblor no muestran bordes.
	var cubrir: Vector2 = pantalla + Vector2.ONE * margen_suelo * 2.0
	_suelo_base = Vector2.ZERO
	_suelo.position = _suelo_base
	_suelo_procedural.position = -Vector2.ONE * margen_suelo
	_suelo_procedural.size = cubrir
	# El centro de las runas, en coordenadas locales del ColorRect.
	(_suelo_procedural.material as ShaderMaterial).set_shader_parameter(&"centro",
			pantalla * 0.5 + Vector2.ONE * margen_suelo)

	var textura: Texture2D = null
	if ResourceLoader.exists(RUTA_SUELO):
		textura = load(RUTA_SUELO) as Texture2D
	_suelo_textura.visible = textura != null
	_suelo_procedural.visible = textura == null
	if textura == null:
		return
	_suelo_textura.texture = textura
	_suelo_textura.position = pantalla * 0.5
	if suelo_en_mosaico:
		_suelo_textura.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_suelo_textura.region_enabled = true
		_suelo_textura.region_rect = Rect2(Vector2.ZERO, cubrir)
	else:
		var escala: float = maxf(cubrir.x / textura.get_width(), cubrir.y / textura.get_height())
		_suelo_textura.scale = Vector2.ONE * escala
