class_name Core
extends StaticBody2D
## El Núcleo Mágico: estático en el centro. Delega la vida en HealthComponent
## y el ataque en GestorDeRunas; solo re-emite señales hacia afuera.
## Controles directos del jugador: PulsoSobrecarga (clic izq./Espacio) y
## EnfoquePrioridad (clic der.).
##
## `estadisticas` (NucleoStats) son las stats globales del build: Poder
## Arcano y Celeridad las lee GestorDeRunas; Escudo y Armadura se aplican
## acá al recibir daño (armadura primero, después escudo, después vida).

signal health_changed(current: int, maximum: int)
signal destroyed
## Se emite con cada golpe recibido (para screen shake, sonido, etc.).
signal danado(cantidad: int)
signal escudo_cambiado(actual: int, maximo: int)

@export var radius: float = 32.0
@export var color: Color = Color(0.3, 0.8, 1.0)
## Multiplicador HDR: con vida llena el Núcleo brilla; al perderla se apaga.
@export var intensidad_brillo: float = 1.6

@export_group("Escudo")
## Segundos sin recibir daño antes de empezar a regenerar el escudo.
@export var retraso_regeneracion_escudo: float = 3.0
## Fracción del escudo máximo que se regenera por segundo.
@export var regeneracion_escudo: float = 0.2
@export var color_escudo: Color = Color(0.45, 0.75, 1.0)

var estadisticas: NucleoStats = NucleoStats.new()
var escudo: float = 0.0
var _sin_danio: float = 0.0

@onready var health: HealthComponent = $HealthComponent
@onready var runas: GestorDeRunas = $GestorDeRunas
@onready var _flash: FlashComponent = $FlashComponent
@onready var pulso: PulsoSobrecarga = $PulsoSobrecarga
@onready var enfoque: EnfoquePrioridad = $EnfoquePrioridad
@onready var energia: EnergiaNucleoVisual = $EnergiaNucleo


func _ready() -> void:
	health.health_changed.connect(_on_health_changed)
	health.died.connect(_on_died)
	runas.pago_vida = pagar_vida
	runas.estadisticas_nucleo = estadisticas
	estadisticas.cambiadas.connect(_on_estadisticas_cambiadas)


func _process(delta: float) -> void:
	if health.is_dead() or estadisticas.escudo_maximo <= 0:
		return
	_sin_danio += delta
	if _sin_danio >= retraso_regeneracion_escudo and escudo < estadisticas.escudo_maximo:
		_set_escudo(escudo + estadisticas.escudo_maximo * regeneracion_escudo * delta)


## Escudo completo (al empezar cada oleada).
func recargar_escudo() -> void:
	_set_escudo(estadisticas.escudo_maximo)


## Aplica el núcleo elegido en el menú + mejoras permanentes.
func aplicar_nucleo(nucleo: NucleoData, vida_extra: int, cantidad_ranuras: int) -> void:
	color = nucleo.color
	energia.set_color_primario(color)
	health.set_max_health(nucleo.vida_base + vida_extra)
	estadisticas.set_ranuras(cantidad_ranuras)
	runas.reconfigurar(estadisticas.ranuras_desbloqueadas, nucleo.runas_iniciales)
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
	_sin_danio = 0.0
	# Armadura: resta plana, pero todo golpe hace al menos 1.
	var restante: int = maxi(amount - estadisticas.armadura, 1)
	if escudo > 0.0:
		var absorbido: int = mini(ceili(escudo), restante)
		_set_escudo(escudo - absorbido)
		restante -= absorbido
	if restante > 0:
		health.take_damage(restante)
	_flash.destellar()
	danado.emit(amount)


func _set_escudo(valor: float) -> void:
	var nuevo: float = clampf(valor, 0.0, float(estadisticas.escudo_maximo))
	if is_equal_approx(nuevo, escudo):
		return
	var redondeo_anterior: int = roundi(escudo)
	escudo = nuevo
	if roundi(escudo) != redondeo_anterior or escudo == 0.0:
		escudo_cambiado.emit(roundi(escudo), estadisticas.escudo_maximo)
		queue_redraw()


func _on_estadisticas_cambiadas() -> void:
	# Más ranuras: el anillo crece conservando las runas.
	runas.set_cantidad_ranuras(estadisticas.ranuras_desbloqueadas)
	# Si subió el escudo máximo, se gana el escudo nuevo de inmediato.
	if escudo < estadisticas.escudo_maximo and _sin_danio >= retraso_regeneracion_escudo:
		_set_escudo(estadisticas.escudo_maximo)
	escudo_cambiado.emit(roundi(escudo), estadisticas.escudo_maximo)
	queue_redraw()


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
	# Escudo: anillo exterior proporcional.
	if estadisticas.escudo_maximo > 0 and escudo > 0.0:
		var proporcion: float = escudo / estadisticas.escudo_maximo
		draw_arc(Vector2.ZERO, radius + 3.0, -PI * 0.5, -PI * 0.5 + TAU * proporcion, 40,
				Color(color_escudo.r * 1.5, color_escudo.g * 1.5, color_escudo.b * 1.5, 0.9), 3.0)
	# Radio de ataque (guía visual).
	draw_arc(Vector2.ZERO, runas.rango, 0.0, TAU, 64, Color(color, 0.2), 1.0)
