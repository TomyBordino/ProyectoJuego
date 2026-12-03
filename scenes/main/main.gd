extends Node2D
## Orquestador de la partida: conecta las señales entre sistemas y es dueño
## de los contenedores de enemigos y proyectiles.
## Main usa process_mode = ALWAYS para leer el input de reinicio en pausa;
## los nodos de gameplay usan PAUSABLE.

@onready var _core: Core = $Core
@onready var _spawner: EnemySpawner = $EnemySpawner
@onready var _enemies: Node2D = $Enemies
@onready var _projectiles: Node2D = $Projectiles
@onready var _hud: HUD = $HUD

var _kills: int = 0
var _is_game_over: bool = false


func _ready() -> void:
	_core.global_position = get_viewport_rect().size * 0.5

	_core.health_changed.connect(_hud.update_health)
	_core.destroyed.connect(_on_core_destroyed)
	_core.weapon.projectile_spawned.connect(_on_projectile_spawned)
	_spawner.enemy_spawned.connect(_on_enemy_spawned)

	_hud.update_health(_core.health.current_health, _core.health.max_health)
	_hud.update_kills(_kills)
	_spawner.start()


func _unhandled_input(event: InputEvent) -> void:
	if _is_game_over and event.is_action_pressed(&"ui_accept"):
		get_tree().paused = false
		get_tree().reload_current_scene()


func _on_enemy_spawned(enemy: Enemy) -> void:
	enemy.died.connect(_on_enemy_died)
	_enemies.add_child(enemy)


func _on_projectile_spawned(projectile: Projectile) -> void:
	_projectiles.add_child(projectile)


func _on_enemy_died(_enemy: Enemy, killed_by_player: bool) -> void:
	if killed_by_player:
		_kills += 1
		_hud.update_kills(_kills)


func _on_core_destroyed() -> void:
	_is_game_over = true
	_spawner.stop()
	_hud.show_game_over()
	get_tree().paused = true
