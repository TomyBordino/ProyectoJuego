extends Node2D
## Orquestador de la partida: conecta las señales entre sistemas y es dueño
## de los contenedores de enemigos y proyectiles.
##
## Flujo: oleada → oleada_completada → tienda → "Siguiente Oleada" → oleada...
## Main usa process_mode = ALWAYS para leer el input de reinicio en pausa;
## los nodos de gameplay usan PAUSABLE.
##
## Meta-progresión: al iniciar lee de SaveManager el núcleo elegido y las
## mejoras permanentes; al perder registra los Fragmentos Arcanos ganados.

@onready var _core: Core = $Core
@onready var _spawner: EnemySpawner = $EnemySpawner
@onready var _enemies: Node2D = $Enemies
@onready var _projectiles: Node2D = $Projectiles
@onready var _oleadas: GestorDeOleadas = $GestorDeOleadas
@onready var _estado: EstadoPartida = $EstadoPartida
@onready var _hud: HUD = $HUD
@onready var _tienda: TiendaUI = $TiendaUI
@onready var _camara: CamaraPrincipal = $Camara

const ESCENA_MENU: String = "res://scenes/menu/menu_principal.tscn"
## Ranuras del anillo sin la mejora "Anillo Expandido".
const RANURAS_BASE: int = 4

var _kills: int = 0
var _is_game_over: bool = false


func _ready() -> void:
	var centro: Vector2 = get_viewport_rect().size * 0.5
	_core.global_position = centro
	_camara.global_position = centro

	_core.health_changed.connect(_hud.update_health)
	_core.destroyed.connect(_on_core_destroyed)
	_core.danado.connect(_on_core_danado)
	_core.runas.proyectil_creado.connect(_on_projectile_spawned)
	_spawner.enemy_spawned.connect(_on_enemy_spawned)

	_estado.esencia_cambiada.connect(_hud.update_esencia)

	_oleadas.oleada_iniciada.connect(_hud.update_oleada)
	_oleadas.tiempo_actualizado.connect(_hud.update_tiempo)
	_oleadas.progreso_actualizado.connect(_hud.update_progreso)
	_oleadas.oleada_completada.connect(_on_oleada_completada)

	_aplicar_meta_progresion() # Antes de configurar la tienda: define las ranuras.

	_tienda.configurar(_estado, _core.runas)
	_tienda.siguiente_oleada_presionada.connect(_on_siguiente_oleada_presionada)
	_tienda.cerrar()

	_hud.update_health(_core.health.current_health, _core.health.max_health)
	_hud.update_kills(_kills)
	_hud.update_esencia(_estado.esencia)

	_oleadas.iniciar_siguiente_oleada()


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
	_enemies.add_child(enemy)


func _on_projectile_spawned(projectile: Node2D) -> void:
	_projectiles.add_child(projectile)


func _on_enemy_died(enemy: Enemy, killed_by_player: bool) -> void:
	if not killed_by_player:
		return
	_estado.agregar_esencia(enemy.data.recompensa_esencia)
	if enemy.data.cuenta_para_oleada: # Los proyectiles enemigos no suman.
		_kills += 1
		_hud.update_kills(_kills)


func _on_oleada_completada(numero: int, recompensa: int) -> void:
	_estado.agregar_esencia(recompensa)
	_tienda.abrir(numero)


func _on_siguiente_oleada_presionada() -> void:
	_tienda.cerrar()
	_oleadas.iniciar_siguiente_oleada()


## Sacudida proporcional al golpe: un Enjambre apenas se nota, un Coloso sí.
func _on_core_danado(cantidad: int) -> void:
	_camara.sacudir_camara(clampf(3.0 + cantidad * 0.4, 3.0, 14.0), 0.25)


func _on_core_destroyed() -> void:
	_camara.sacudir_camara(22.0, 0.7) # La cámara procesa siempre: tiembla en pausa.
	_is_game_over = true
	_oleadas.detener()
	var oleada: int = _oleadas.numero_oleada
	_hud.show_game_over(oleada, SaveManager.registrar_fin_partida(oleada))
	get_tree().paused = true
