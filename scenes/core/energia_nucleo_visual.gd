class_name EnergiaNucleoVisual
extends ColorRect
## Visual del Núcleo (hijo de Core) con res://shaders/energia_nucleo.gdshader.
## Se configura solo: si no tiene material lo crea por código.
## Animaciones:
## - Latido continuo (Tween en bucle sobre `scale`).
## - Retroceso elástico cada vez que una runa dispara (se corre en sentido
##   contrario al objetivo y vuelve con TRANS_ELASTIC).
## - Pulso de Sobrecarga: `sobrecarga` sube a 1, se sostiene durante la
##   aceleración y baja; además lanza un AnilloExpansivo.
## - Se apaga con la vida del Núcleo y destella al recibir golpes.

const SHADER_ENERGIA: Shader = preload("res://shaders/energia_nucleo.gdshader")

@export var pulso: PulsoSobrecarga
@export var gestor: GestorDeRunas
## Tamaño del rect respecto del radio del Núcleo (lugar para ondas y anillos).
@export var escala_tamano: float = 1.9
@export var velocidad_flujo: float = 0.6
## Velocidad del flujo con sobrecarga = 1 (x veces la normal).
@export var multiplicador_sobrecarga: float = 3.5
@export var tiempo_subida: float = 0.12
@export var tiempo_bajada: float = 0.6
@export var duracion_destello: float = 0.12

@export_group("Sprite")
## PNG opcional del Núcleo. Si existe, reemplaza al cristal del shader
## (quedan las ondas y los anillos encima) y hereda latido y retroceso.
@export_file("*.png") var ruta_sprite: String = "res://assets/sprites/nucleo_cristal.png"
## Ancho del sprite relativo al rect de energía.
@export var tamano_sprite_relativo: float = 0.9
## Multiplicador HDR: > 1 hace florecer el centro brillante del PNG.
@export var brillo_sprite: float = 1.15
## Giro lento y constante del cristal (rad/s). Se duplica en Sobrecarga.
@export var velocidad_rotacion_sprite: float = 0.3

@export_group("Latido")
@export var escala_latido: float = 1.05
@export var periodo_latido: float = 1.1

@export_group("Retroceso")
## Píxeles que se corre al disparar.
@export var distancia_retroceso: float = 4.0
@export var duracion_retroceso: float = 0.35
## Mínimo entre retrocesos (con muchas runas, si no, tiembla sin parar).
@export var intervalo_minimo_retroceso: float = 0.08

@export_group("Onda expansiva")
@export var radio_onda: float = 260.0
@export var duracion_onda: float = 0.45

var sobrecarga: float = 0.0:
	set(valor):
		sobrecarga = valor
		if _material != null:
			_material.set_shader_parameter(&"sobrecarga", valor)
var destello: float = 0.0:
	set(valor):
		destello = valor
		if _material != null:
			_material.set_shader_parameter(&"destello", valor)

var _material: ShaderMaterial
var _sprite: Sprite2D
var _vida: float = 1.0
var _fase: float = 0.0
var _posicion_reposo: Vector2 = Vector2.ZERO
var _ultimo_retroceso_ms: int = 0
var _tween_sobrecarga: Tween
var _tween_destello: Tween
var _tween_retroceso: Tween
var _tween_latido: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_configurar_material()
	var core := get_parent() as Core
	if core != null:
		var lado: float = core.radius * 2.0 * escala_tamano
		size = Vector2(lado, lado)
		position = -size * 0.5
		_material.set_shader_parameter(&"radio_cristal", 1.0 / escala_tamano)
		set_color_primario(core.color)
		core.health_changed.connect(_on_vida_cambiada)
		core.danado.connect(_on_danado)
		if gestor == null:
			gestor = core.get_node_or_null(^"GestorDeRunas") as GestorDeRunas
	pivot_offset = size * 0.5 # Escala desde el centro.
	_crear_sprite()
	_posicion_reposo = position
	if pulso != null:
		pulso.activado.connect(_on_pulso_activado)
	if gestor != null:
		gestor.runa_lanzada.connect(_on_runa_lanzada)
	_iniciar_latido()


func _process(delta: float) -> void:
	_fase += delta * velocidad_flujo * lerpf(1.0, multiplicador_sobrecarga, sobrecarga)
	_material.set_shader_parameter(&"fase", _fase)
	if _sprite != null:
		_sprite.rotation += velocidad_rotacion_sprite * (1.0 + sobrecarga) * delta
		# Más brillo en Sobrecarga y al recibir golpes; se apaga con la vida.
		var brillo: float = brillo_sprite * lerpf(0.55, 1.0, _vida) \
				* (1.0 + sobrecarga * 0.6) + destello * 1.5
		_sprite.modulate = Color(brillo, brillo, brillo)


func _crear_sprite() -> void:
	if ruta_sprite.is_empty() or not ResourceLoader.exists(ruta_sprite):
		return
	var textura := load(ruta_sprite) as Texture2D
	if textura == null:
		return
	_sprite = Sprite2D.new()
	_sprite.texture = textura
	_sprite.position = size * 0.5
	_sprite.show_behind_parent = true # Ondas y anillos del shader por encima.
	_sprite.scale = Vector2.ONE * size.x * tamano_sprite_relativo \
			/ float(maxi(textura.get_width(), textura.get_height()))
	add_child(_sprite)
	_material.set_shader_parameter(&"mostrar_cristal", 0.0)


func set_color_primario(color_nuevo: Color) -> void:
	_material.set_shader_parameter(&"color_primario", color_nuevo)


## Crea el ShaderMaterial si falta (o duplica el de la escena) y le asigna
## el shader correcto: nada depende de acordarse de hacerlo en el Inspector.
func _configurar_material() -> void:
	var existente := material as ShaderMaterial
	if existente != null and existente.shader == SHADER_ENERGIA:
		_material = existente.duplicate() as ShaderMaterial
	else:
		_material = ShaderMaterial.new()
		_material.shader = SHADER_ENERGIA
	material = _material


func _iniciar_latido() -> void:
	_tween_latido = create_tween().set_loops()
	var mitad: float = periodo_latido * 0.5
	# Subida rápida y bajada lenta: se lee como un latido, no como un vaivén.
	_tween_latido.tween_property(self, ^"scale", Vector2.ONE * escala_latido, mitad * 0.4) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween_latido.tween_property(self, ^"scale", Vector2.ONE, mitad * 1.6) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_runa_lanzada(_ranura: int, _runa: RunaInstancia, objetivo: Node2D) -> void:
	var ahora: int = Time.get_ticks_msec()
	if ahora - _ultimo_retroceso_ms < roundi(intervalo_minimo_retroceso * 1000.0):
		return
	_ultimo_retroceso_ms = ahora
	var direccion: Vector2 = Vector2.ZERO
	if is_instance_valid(objetivo):
		direccion = (get_parent() as Node2D).global_position.direction_to(objetivo.global_position)
	if direccion == Vector2.ZERO:
		direccion = Vector2.from_angle(randf() * TAU)
	if _tween_retroceso != null and _tween_retroceso.is_valid():
		_tween_retroceso.kill()
	position = _posicion_reposo - direccion * distancia_retroceso
	_tween_retroceso = create_tween()
	_tween_retroceso.tween_property(self, ^"position", _posicion_reposo, duracion_retroceso) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _on_pulso_activado(_direccion: Vector2) -> void:
	if _tween_sobrecarga != null and _tween_sobrecarga.is_valid():
		_tween_sobrecarga.kill()
	var sostener: float = maxf(pulso.duracion_aceleracion - tiempo_subida - tiempo_bajada, 0.0)
	_tween_sobrecarga = create_tween()
	_tween_sobrecarga.tween_property(self, ^"sobrecarga", 1.0, tiempo_subida) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween_sobrecarga.tween_interval(sostener)
	_tween_sobrecarga.tween_property(self, ^"sobrecarga", 0.0, tiempo_bajada) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var anillo := AnilloExpansivo.new()
	Efectos.agregar(self, anillo)
	anillo.lanzar((get_parent() as Node2D).global_position, radio_onda,
			pulso.color_aceleracion, duracion_onda)


func _on_vida_cambiada(actual: int, maxima: int) -> void:
	_vida = float(actual) / float(maxi(maxima, 1))
	_material.set_shader_parameter(&"vida", _vida)


func _on_danado(_cantidad: int) -> void:
	if _tween_destello != null and _tween_destello.is_valid():
		_tween_destello.kill()
	destello = 1.0
	_tween_destello = create_tween()
	_tween_destello.tween_property(self, ^"destello", 0.0, duracion_destello)
