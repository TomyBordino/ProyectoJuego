class_name Core
extends StaticBody2D
## El Núcleo Mágico: estático en el centro. Delega la vida en HealthComponent
## y el ataque en GestorDeRunas; solo re-emite señales hacia afuera.
## Controles directos del jugador: PulsoSobrecarga (clic izq./Espacio) y
## EnfoquePrioridad (clic der.).

signal health_changed(current: int, maximum: int)
signal destroyed
## Se emite con cada golpe recibido (para screen shake, sonido, etc.).
signal danado(cantidad: int)

@export var radius: float = 32.0
@export var color: Color = Color(0.3, 0.8, 1.0)
## Multiplicador HDR: con vida llena el Núcleo brilla; al perderla se apaga.
@export var intensidad_brillo: float = 1.6

@onready var health: HealthComponent = $HealthComponent
@onready var runas: GestorDeRunas = $GestorDeRunas
@onready var _flash: FlashComponent = $FlashComponent
@onready var pulso: PulsoSobrecarga = $PulsoSobrecarga
@onready var enfoque: EnfoquePrioridad = $EnfoquePrioridad


func _ready() -> void:
	health.health_changed.connect(_on_health_changed)
	health.died.connect(_on_died)
	runas.pago_vida = pagar_vida


## Aplica el núcleo elegido en el menú + mejoras permanentes.
func aplicar_nucleo(nucleo: NucleoData, vida_extra: int, cantidad_ranuras: int) -> void:
	color = nucleo.color
	health.set_max_health(nucleo.vida_base + vida_extra)
	runas.reconfigurar(cantidad_ranuras, nucleo.runas_iniciales)
	runas.set_bonus_por_elemento(nucleo.get_bonus_por_elemento())
	queue_redraw()


## Costo de runas como Núcleo Inestable: nunca puede matar al Núcleo.
## Sin flash ni sacudida: es un costo, no un golpe.
func pagar_vida(cantidad: int) -> bool:
	if health.current_health <= cantidad:
		return false
	health.take_damage(cantidad)
	return true


func take_damage(amount: int) -> void:
	if amount <= 0 or health.is_dead():
		return
	health.take_damage(amount)
	_flash.destellar()
	danado.emit(amount)


func _on_health_changed(current: int, maximum: int) -> void:
	health_changed.emit(current, maximum)
	queue_redraw()


## Main los apaga fuera del combate (tienda, reliquias, game over).
func set_controles_activos(activos: bool) -> void:
	pulso.activo = activos
	enfoque.activo = activos
	if not activos:
		enfoque.limpiar()


func _on_died() -> void:
	runas.set_activo(false)
	set_controles_activos(false)
	destroyed.emit()


func _draw() -> void:
	# Placeholder visual: el núcleo se oscurece a medida que pierde vida.
	var hp_ratio: float = float(health.current_health) / float(health.max_health)
	var intensidad: float = lerpf(0.5, intensidad_brillo, hp_ratio)
	draw_circle(Vector2.ZERO, radius,
			Color(color.r * intensidad, color.g * intensidad, color.b * intensidad))
	# Radio de ataque (guía visual).
	draw_arc(Vector2.ZERO, runas.rango, 0.0, TAU, 64, Color(color, 0.2), 1.0)
