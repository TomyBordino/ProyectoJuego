class_name Enemy
extends Area2D
## Enemigo genérico configurado por un EnemigoData (arquetipo).
##
## - PERSEGUIR: avanza al Núcleo y le hace daño por contacto.
## - A_DISTANCIA: se detiene a `distancia_preferida` y cada
##   `intervalo_ataque` pide invocar `data.invocacion` (proyectil o minion).
## - Escudo opcional (frontal o total) que absorbe daño.
## - Estados alterados vía EstadosComponent + reacción Sobrecarga.

signal died(enemy: Enemy, killed_by_player: bool)
## El spawner escucha esta señal y crea la invocación como un enemigo más.
## `direccion` solo la usan las invocaciones LINEA_RECTA (ZERO = hacia el Núcleo).
signal invocacion_solicitada(data: EnemigoData, posicion: Vector2, direccion: Vector2)

const COLOR_ESCARCHA: Color = Color(0.5, 0.75, 1.0)
const COLOR_QUEMADURA: Color = Color(1.0, 0.5, 0.1)
const COLOR_ESCUDO: Color = Color(0.85, 0.95, 1.0)
const COLOR_SOBRECARGA: Color = Color(0.6, 0.95, 1.0)
const COLOR_PIEDRA: Color = Color(0.55, 0.55, 0.6)
const ESCENA_NUMERO: PackedScene = preload("res://scenes/efectos/damage_number.tscn")
const ESCENA_PARTICULAS: PackedScene = preload("res://scenes/efectos/particulas_muerte.tscn")

@export var data: EnemigoData

@export_group("Sobrecarga (Hielo + Rayo)")
@export var radio_sobrecarga: float = 80.0
## Daño de la detonación = daño del golpe de rayo × multiplicador + base.
@export var multiplicador_sobrecarga: float = 1.5
@export var danio_sobrecarga_base: int = 5

@export_group("Game feel")
@export var sacudida_sobrecarga: float = 6.0
@export var duracion_sacudida_sobrecarga: float = 0.18

## Hit-stop si una Sobrecarga alcanza al menos a tantos enemigos
## (1 = toda reacción elemental congela el impacto).
@export var enemigos_reaccion_masiva: int = 1

@export_group("Sinergia Fuego 4")
## Explosión al morir con Quemadura: radio y daño (fracción de su vida
## máxima + 2 s de su quemadura acumulada).
@export var radio_explosion_fuego: float = 85.0
@export var fraccion_vida_explosion: float = 0.2

@export_group("Reliquias")
## Brasa Eterna: radio en que se contagia la Quemadura al morir.
@export var radio_contagio: float = 90.0

@export_group("Empuje")
## Fricción exponencial del empuje: más alto = frena antes. Con 4.5, un
## impulso de 450 desplaza ~100 px y se apaga suavemente.
@export var friccion_empuje: float = 4.5

@export_group("Animación")
## Aparición: escala 0 -> 1 con rebote (TRANS_BACK).
@export var duracion_aparicion: float = 0.3
## Paso al caminar (vista 3/4): leve inclinación (radianes), rebote vertical
## (px por cada 14 px de radio) y aplastamiento al "pisar".
@export var amplitud_bamboleo: float = 0.07
@export var altura_rebote: float = 3.0
@export var aplastamiento_paso: float = 0.06
## Px/frame de avance horizontal necesarios para voltearse (evita parpadeo).
@export var umbral_volteo: float = 0.15
## Sombra elíptica en el piso: ancla al enemigo en la perspectiva 3/4.
@export var color_sombra: Color = Color(0.0, 0.0, 0.0, 0.35)
## Píxeles recorridos por "paso" completo, relativo al radio (más grande = más lento).
@export var longitud_paso_relativa: float = 2.4

@export_group("Constructo procedural")
## Intensidad HDR del contorno neón y del núcleo (> 1 = brilla con el Glow).
@export var intensidad_neon: float = 1.7
@export var intensidad_nucleo: float = 2.2
@export var grosor_contorno: float = 2.0

@export_group("Disolución")
## Duración de la disolución al morir (el nodo se libera al terminar).
@export var duracion_disolucion: float = 0.35
## Color del borde si el golpe final no tenía elemento.
@export var color_disolucion_neutro: Color = Color(0.85, 0.9, 1.0)

var _target: Node2D = null
var _start_position: Vector2 = Vector2.ZERO
var _dying: bool = false
var _multiplicador_vida: float = 1.0
var _multiplicador_velocidad: float = 1.0
var _velocidad: float = 0.0
var _escudo: float = 0.0
var _escudo_maximo: float = 0.0
var _empuje: Vector2 = Vector2.ZERO
var _cooldown_ataque: float = 0.0
var _direccion_fija: Vector2 = Vector2.ZERO
## Elemento del último golpe recibido: tiñe el borde de la disolución.
var _ultimo_elemento: int = Danio.SIN_ELEMENTO
## Copia propia del material (disolución + flash): cada enemigo anima el suyo.
var _material_disolucion: ShaderMaterial
## Escala animada por la aparición; el bamboleo se aplica encima.
var _escala_aparicion: float = 1.0
var _fase_paso: float = 0.0
var _intensidad_paso: float = 0.0
var _anima_movimiento: bool = true
## Sprite del arquetipo (null = forma procedural de _draw).
var _sprite: Sprite2D
var _escala_base_sprite: Vector2 = Vector2.ONE
var _sombra: Polygon2D
## Vista 3/4: hacia qué lado mira (solo izquierda/derecha).
var _mirando_izquierda: bool = false
## Estado del paso, aplicado solo a lo visual (la colisión no se mueve).
var _rebote: float = 0.0
var _inclinacion: float = 0.0
var _aplastar: float = 0.0
## Tiempo propio para el latido del núcleo (desfasado entre enemigos).
var _tiempo_vida: float = 0.0

const COLOR_CONSTRUCTO: Color = Color(0.08, 0.085, 0.11)
const SHADER_DISOLUCION: Shader = preload("res://shaders/disolucion_enemigo.gdshader")
## Ruido compartido por TODOS los enemigos: generarlo una vez y no 300.
static var _ruido_compartido: NoiseTexture2D

@onready var _health: HealthComponent = $HealthComponent
@onready var _estados: EstadosComponent = $EstadosComponent
@onready var _forma: CollisionShape2D = $CollisionShape2D
@onready var _flash: FlashComponent = $FlashComponent


func setup(p_data: EnemigoData, start_position: Vector2, target: Node2D,
		multiplicador_vida: float = 1.0, multiplicador_velocidad: float = 1.0,
		direccion: Vector2 = Vector2.ZERO) -> void:
	if p_data != null: # null = usar el `data` asignado en la escena (Jefes).
		data = p_data
	_direccion_fija = direccion.normalized()
	_start_position = start_position
	_target = target
	_multiplicador_vida = multiplicador_vida
	_multiplicador_velocidad = multiplicador_velocidad


func _ready() -> void:
	assert(data != null, "Enemy necesita un EnemigoData (usar setup()).")
	global_position = _start_position
	add_to_group(&"enemies")
	_configurar_material()
	_crear_sombra()
	_crear_sprite()
	# Las balas enemigas (LINEA_RECTA) no aparecen con rebote ni bambolean.
	_anima_movimiento = data.comportamiento != EnemigoData.Comportamiento.LINEA_RECTA
	if _anima_movimiento:
		_animar_aparicion()

	var forma := CircleShape2D.new()
	forma.radius = data.radio
	_forma.shape = forma

	_velocidad = data.velocidad * _multiplicador_velocidad
	_health.set_max_health(roundi(data.vida_base * _multiplicador_vida))
	_escudo_maximo = data.escudo_maximo * _multiplicador_vida
	_escudo = _escudo_maximo
	_cooldown_ataque = data.intervalo_ataque * 0.5

	_health.died.connect(_on_health_died)
	_estados.danio_periodico.connect(_on_danio_periodico)
	_estados.estados_cambiados.connect(queue_redraw)
	body_entered.connect(_on_body_entered)
	if data.comportamiento == EnemigoData.Comportamiento.LINEA_RECTA \
			and _direccion_fija == Vector2.ZERO and is_instance_valid(_target):
		_direccion_fija = global_position.direction_to(_target.global_position)


func _physics_process(delta: float) -> void:
	# Decaimiento exponencial: frena rápido al principio y suave al final.
	_empuje = _empuje * exp(-friccion_empuje * delta)
	if _empuje.length_squared() < 1.0:
		_empuje = Vector2.ZERO

	var posicion_previa: Vector2 = global_position
	if is_instance_valid(_target):
		_actualizar_comportamiento(delta)
	# Avance propio (sin el empuje): un golpe no lo hace darse vuelta.
	var avance: Vector2 = global_position - posicion_previa
	global_position += _empuje * delta
	_actualizar_orientacion(avance.x)
	if _anima_movimiento:
		_actualizar_bamboleo(avance.length(), delta)
	_tiempo_vida += delta
	if _sprite == null:
		queue_redraw() # Núcleo que late y paso del constructo.
	else:
		_actualizar_sprite()


# --- Material y animaciones procedurales -----------------------------------

## Crea (o duplica) el ShaderMaterial de disolución por código y le asigna
## el ruido: no depende de que la escena lo tenga bien configurado.
## Duplicar es clave: si no, un enemigo que se disuelve (o parpadea)
## arrastraría a todos los que comparten el recurso.
func _configurar_material() -> void:
	var existente := material as ShaderMaterial
	if existente != null and existente.shader == SHADER_DISOLUCION:
		_material_disolucion = existente.duplicate() as ShaderMaterial
	else:
		_material_disolucion = ShaderMaterial.new()
		_material_disolucion.shader = SHADER_DISOLUCION
	if _material_disolucion.get_shader_parameter(&"noise_texture") == null:
		_material_disolucion.set_shader_parameter(&"noise_texture", get_ruido_compartido())
	_material_disolucion.set_shader_parameter(&"progreso", 0.0)
	material = _material_disolucion


static func get_ruido_compartido() -> NoiseTexture2D:
	if _ruido_compartido == null:
		var ruido := FastNoiseLite.new()
		ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		ruido.frequency = 0.04
		ruido.fractal_octaves = 3
		_ruido_compartido = NoiseTexture2D.new()
		_ruido_compartido.width = 128
		_ruido_compartido.height = 128
		_ruido_compartido.seamless = true
		_ruido_compartido.noise = ruido
	return _ruido_compartido


## Si el arquetipo tiene PNG, lo muestra debajo de los anillos de estado.
## use_parent_material: hereda disolución y flash del enemigo.
func _crear_sprite() -> void:
	var textura: Texture2D = data.cargar_sprite()
	if textura == null:
		return
	_sprite = Sprite2D.new()
	_sprite.texture = textura
	_sprite.use_parent_material = true
	_sprite.show_behind_parent = true # Quemadura y escudo se dibujan encima.
	if data.escala_sprite != Vector2.ZERO:
		_escala_base_sprite = data.escala_sprite
	else:
		var ancho: float = data.radio * 2.0 * data.tamano_sprite_relativo
		_escala_base_sprite = Vector2.ONE * ancho \
				/ float(maxi(textura.get_width(), textura.get_height()))
	add_child(_sprite) # Después de la sombra: se dibuja encima de ella.
	_actualizar_sprite()
	# El ruido sigue la UV del sprite: la disolución lo recorre entero.
	_material_disolucion.set_shader_parameter(&"usar_uv", true)


func _animar_aparicion() -> void:
	# 0.01 y no 0: una escala nula rompe la transformada de la colisión.
	_escala_aparicion = 0.01
	scale = Vector2.ONE * _escala_aparicion
	_fase_paso = randf() * TAU # Que no bamboleen todos sincronizados.
	var tween: Tween = create_tween()
	tween.tween_property(self, ^"_escala_aparicion", 1.0, duracion_aparicion) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Paso procedural (hasta conectar SpriteFrames): rebote vertical, leve
## inclinación alternada y aplastamiento al apoyar, proporcional a lo que
## camina; quieto (tiradores en posición, congelados) vuelve a reposo.
## Solo afecta lo visual: el nodo no rota y la colisión queda fija.
func _actualizar_bamboleo(distancia: float, delta: float) -> void:
	var moviendose: bool = distancia > 0.05
	_intensidad_paso = move_toward(_intensidad_paso, 1.0 if moviendose else 0.0, delta * 4.0)
	_fase_paso += distancia / maxf(data.radio * longitud_paso_relativa, 1.0) * TAU
	var paso: float = absf(sin(_fase_paso)) # Dos "saltitos" por ciclo.
	_rebote = paso * altura_rebote * (data.radio / 14.0) * _intensidad_paso
	_inclinacion = sin(_fase_paso) * amplitud_bamboleo * _intensidad_paso
	_aplastar = (1.0 - paso) * aplastamiento_paso * _intensidad_paso # Al tocar el piso.
	scale = Vector2.ONE * _escala_aparicion


## Vista 3/4: solo izquierda/derecha. Si casi no avanza en X (tirador en
## posición, subiendo en vertical), mira hacia el Núcleo.
func _actualizar_orientacion(avance_x: float) -> void:
	if absf(avance_x) > umbral_volteo:
		_mirando_izquierda = avance_x < 0.0
	elif is_instance_valid(_target) and absf(_target.global_position.x - global_position.x) > 4.0:
		_mirando_izquierda = _target.global_position.x < global_position.x


func _actualizar_sprite() -> void:
	_sprite.flip_h = _mirando_izquierda != data.sprite_mira_izquierda
	_sprite.position = Vector2(0.0, data.desplazamiento_sprite_y - _rebote)
	_sprite.rotation = _inclinacion
	_sprite.scale = _escala_base_sprite * Vector2(1.0 + _aplastar, 1.0 - _aplastar)


## Elipse oscura bajo el enemigo (detrás del cuerpo y del sprite).
func _crear_sombra() -> void:
	if data.comportamiento == EnemigoData.Comportamiento.LINEA_RECTA:
		return # Las balas no proyectan sombra.
	_sombra = Polygon2D.new()
	_sombra.show_behind_parent = true
	_sombra.color = color_sombra
	var puntos := PackedVector2Array()
	for i: int in 20:
		var angulo: float = TAU * i / 20.0
		puntos.append(Vector2(cos(angulo) * data.radio * 0.95, sin(angulo) * data.radio * 0.38))
	_sombra.polygon = puntos
	_sombra.position = Vector2(0.0, data.radio * 0.8)
	add_child(_sombra)


## Punto de extensión: los Jefes lo sobrescriben con su máquina de estados.
func _actualizar_comportamiento(delta: float) -> void:
	var multiplicador: float = _estados.get_multiplicador_velocidad()
	if data.comportamiento == EnemigoData.Comportamiento.LINEA_RECTA:
		global_position += _direccion_fija * _velocidad * multiplicador * delta
		if global_position.distance_to(_target.global_position) > 1500.0:
			_die(false) # Bala perdida fuera de pantalla.
		return

	var limite: float = data.distancia_preferida if data.es_a_distancia() else 0.0
	var distancia: float = _mover_hacia_objetivo(delta, limite)
	if data.es_a_distancia() and distancia <= limite + 1.0:
		_procesar_ataque(delta * multiplicador) # La escarcha también frena el ataque.


## Avanza hacia el objetivo sin acercarse más que `limite`. Devuelve la
## distancia previa al movimiento.
func _mover_hacia_objetivo(delta: float, limite: float) -> float:
	var destino: Vector2 = _target.global_position
	var distancia: float = global_position.distance_to(destino)
	var velocidad: float = _velocidad * _estados.get_multiplicador_velocidad()
	var paso: float = minf(velocidad * delta, maxf(distancia - limite, 0.0))
	global_position += global_position.direction_to(destino) * paso
	return distancia


# --- Daño ------------------------------------------------------------------

func recibir_danio(danio: Danio) -> void:
	if _dying or danio.cantidad <= 0:
		return
	_ultimo_elemento = danio.elemento

	if danio.empuje > 0.0:
		aplicar_empuje(danio.direccion * danio.empuje)

	var vida_antes: int = _health.current_health
	var escudo_antes: float = _escudo
	var provoca_sobrecarga: bool = _estados.aplicar_impacto(danio)
	var danio_a_vida: int = _absorber_con_escudo(danio)
	if danio_a_vida > 0:
		_health.take_damage(danio_a_vida)
	queue_redraw()
	# Medidor de daño: solo lo realmente quitado (sin "overkill"); la baja
	# cuenta para la runa del golpe final.
	if danio.fuente != null:
		var murio: bool = vida_antes > 0 and _health.current_health <= 0
		danio.fuente.registrar_danyo(
				float(vida_antes - _health.current_health) + (escudo_antes - _escudo), murio)

	_flash.destellar()
	_mostrar_numero(danio_a_vida if danio_a_vida > 0 else danio.cantidad,
			_tipo_numero(danio, danio_a_vida))

	if provoca_sobrecarga:
		_detonar_sobrecarga(danio)


func is_dying() -> bool:
	return _dying


func esta_congelado() -> bool:
	return _estados.esta_congelado()


func tiene_estado_alterado() -> bool:
	return _estados.tiene_estado_alterado()


## Impulso físico (px/s) que decae con `friccion_empuje`. La resistencia al
## empuje del arquetipo lo reduce (el Coloso apenas se mueve).
func aplicar_empuje(impulso: Vector2) -> void:
	if _dying:
		return
	_empuje += impulso * (1.0 - data.resistencia_empuje)


func aplicar_quemadura(dps: float) -> void:
	if not _dying:
		_estados.agregar_quemadura(dps)


func aplicar_escarcha() -> void:
	if not _dying:
		_estados.aplicar_escarcha()
		queue_redraw()


## Desplaza al enemigo hacia `punto` (Orbe Gravitatorio). La resistencia al
## empuje también reduce la atracción: el Coloso apenas se mueve.
func aplicar_atraccion(punto: Vector2, distancia: float) -> void:
	if _dying:
		return
	var paso: float = distancia * (1.0 - data.resistencia_empuje)
	global_position = global_position.move_toward(punto, paso)


## Devuelve el daño que pasa a la vida tras el escudo.
func _absorber_con_escudo(danio: Danio) -> int:
	if _escudo <= 0.0 or not _escudo_cubre(danio.direccion):
		return danio.cantidad
	var multiplicador: float = data.multiplicador_elemental_escudo if danio.es_elemental() else 1.0
	var efectivo: float = danio.cantidad * multiplicador
	if efectivo < _escudo:
		_escudo -= efectivo
		return 0
	var sobrante: float = (efectivo - _escudo) / multiplicador
	_escudo = 0.0
	return roundi(sobrante)


func _escudo_cubre(direccion_golpe: Vector2) -> bool:
	if not data.escudo_frontal:
		return true
	if direccion_golpe == Vector2.ZERO or not is_instance_valid(_target):
		return false # Daño sin dirección (explosiones) rodea el escudo frontal.
	var frente: Vector2 = global_position.direction_to(_target.global_position)
	# Un golpe frontal viaja en sentido contrario a hacia donde mira el enemigo.
	return direccion_golpe.normalized().dot(frente) <= -cos(deg_to_rad(data.angulo_escudo * 0.5))


func _detonar_sobrecarga(danio_rayo: Danio) -> void:
	var centro: Vector2 = global_position
	var danio_extra: int = roundi(danio_rayo.cantidad * multiplicador_sobrecarga) \
			+ danio_sobrecarga_base

	var efecto := EfectoExplosion.new()
	efecto.configurar(centro, radio_sobrecarga, COLOR_SOBRECARGA)
	Efectos.agregar(self, efecto)
	Efectos.sacudir_camara(self, sacudida_sobrecarga, duracion_sacudida_sobrecarga)
	EstadoPartida.notificar_reaccion() # Reliquia: Piedra Alquímica.

	var alcanzados: int = 0
	for nodo: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemigo := nodo as Enemy
		if enemigo == null or enemigo.is_dying():
			continue
		if centro.distance_to(enemigo.global_position) <= radio_sobrecarga + enemigo.data.radio:
			var reaccion := Danio.reaccion(danio_extra)
			reaccion.fuente = danio_rayo.fuente # La reacción cuenta para el rayo.
			enemigo.recibir_danio(reaccion)
			alcanzados += 1
	if alcanzados >= enemigos_reaccion_masiva:
		JuiceManager.hit_stop() # Reacción elemental: el golpe "pesa".


func _on_danio_periodico(cantidad: int, reparto: Dictionary) -> void:
	# La quemadura va directo a la vida: atraviesa escudos.
	if _dying:
		return
	_ultimo_elemento = RunaData.Elemento.FUEGO
	_mostrar_numero(cantidad, DamageNumber.Tipo.QUEMADURA)
	var vida_antes: int = _health.current_health
	_health.take_damage(cantidad)
	var quitado: float = float(vida_antes - _health.current_health)
	var murio: bool = vida_antes > 0 and _health.current_health <= 0
	# La baja por quemadura es de la runa que más aportó a las llamas.
	var principal: RunaInstancia = null
	for fuente: RunaInstancia in reparto:
		if principal == null or float(reparto[fuente]) > float(reparto[principal]):
			principal = fuente
	for fuente: RunaInstancia in reparto:
		fuente.registrar_danyo(quitado * float(reparto[fuente]), murio and fuente == principal)


# --- Ataque a distancia ----------------------------------------------------

func _procesar_ataque(delta: float) -> void:
	if data.invocacion == null:
		return
	_cooldown_ataque -= delta
	if _cooldown_ataque > 0.0:
		return
	_cooldown_ataque = data.intervalo_ataque

	var frente: Vector2 = global_position.direction_to(_target.global_position)
	var origen: Vector2 = global_position + frente * (data.radio + data.invocacion.radio + 2.0)
	for i: int in data.cantidad_por_ataque:
		var dispersion := Vector2.ZERO
		if data.cantidad_por_ataque > 1:
			dispersion = Vector2(randf_range(-20.0, 20.0), randf_range(-20.0, 20.0))
		invocacion_solicitada.emit(data.invocacion, origen + dispersion, Vector2.ZERO)


# --- Ciclo de vida ---------------------------------------------------------

func _on_body_entered(body: Node2D) -> void:
	var core := body as Core
	if core == null or _dying:
		return
	core.take_damage(data.danio_contacto)
	_die(false)


func _on_health_died() -> void:
	_die(true)


func _die(killed_by_player: bool) -> void:
	if _dying:
		return
	_dying = true
	_emitir_particulas_muerte()
	_explotar_si_quemado(killed_by_player)
	_contagiar_quemadura()
	died.emit(self, killed_by_player)
	_disolver()


## Deja de ser un enemigo "jugable" (sin colisión, fuera del grupo, quieto)
## y se disuelve en `duracion_disolucion` con un borde del color del
## elemento que dio el golpe final. Recién ahí se libera.
func _disolver() -> void:
	remove_from_group(&"enemies")
	set_deferred(&"monitoring", false)
	set_deferred(&"monitorable", false)
	_forma.set_deferred(&"disabled", true)
	set_physics_process(false)
	if _sombra != null:
		create_tween().tween_property(_sombra, ^"modulate:a", 0.0, duracion_disolucion)
	if _material_disolucion == null or duracion_disolucion <= 0.0:
		queue_free()
		return
	var color_final: Color = get_color_disolucion()
	_material_disolucion.set_shader_parameter(&"progreso", 0.0)
	# Arranca casi blanco y se tiñe del elemento: se lee como "impacto -> elemento".
	_material_disolucion.set_shader_parameter(&"color_borde", Color.WHITE)
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(_material_disolucion, ^"shader_parameter/progreso", 1.0,
			duracion_disolucion).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_material_disolucion, ^"shader_parameter/color_borde", color_final,
			duracion_disolucion * 0.4)
	tween.chain().tween_callback(queue_free)


func get_color_disolucion() -> Color:
	if _ultimo_elemento == Danio.SIN_ELEMENTO:
		return color_disolucion_neutro
	return RunaData.color_de_elemento(_ultimo_elemento as RunaData.Elemento)


# --- Feedback visual -------------------------------------------------------

func _tipo_numero(danio: Danio, danio_a_vida: int) -> DamageNumber.Tipo:
	if danio.es_reaccion:
		return DamageNumber.Tipo.REACCION
	if danio_a_vida <= 0:
		return DamageNumber.Tipo.ESCUDO # Todo lo absorbió el escudo.
	if danio.es_critico:
		return DamageNumber.Tipo.CRITICO
	return DamageNumber.Tipo.NORMAL


func _mostrar_numero(cantidad: int, tipo: DamageNumber.Tipo) -> void:
	if cantidad <= 0:
		return
	var numero := ESCENA_NUMERO.instantiate() as DamageNumber
	numero.configurar(global_position + Vector2(0.0, -data.radio), cantidad, tipo)
	Efectos.agregar(self, numero)


## Sinergia Fuego 4: al morir quemándose, explota con daño de Fuego (que
## a su vez quema a los vecinos y puede encadenar más explosiones).
func _explotar_si_quemado(killed_by_player: bool) -> void:
	if not killed_by_player or _estados.get_stacks_quemadura() == 0 \
			or not SinergiaManager.activa(RunaData.Elemento.FUEGO, 4):
		return
	var cantidad: int = maxi(roundi(_health.max_health * fraccion_vida_explosion
			+ _estados.get_dps_quemadura() * 2.0), 1)
	var efecto := EfectoExplosion.new()
	efecto.configurar(global_position, radio_explosion_fuego, COLOR_QUEMADURA, 0.3)
	Efectos.agregar(self, efecto)
	for nodo: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemigo := nodo as Enemy
		if enemigo == null or enemigo == self or enemigo.is_dying():
			continue
		if global_position.distance_to(enemigo.global_position) \
				<= radio_explosion_fuego + enemigo.data.radio:
			var hacia: Vector2 = global_position.direction_to(enemigo.global_position)
			# Diferido: estamos dentro de la muerte de este enemigo.
			enemigo.recibir_danio.call_deferred(Danio.crear(cantidad, RunaData.Elemento.FUEGO,
					hacia, 150.0))


## Reliquia Brasa Eterna: al morir en llamas, contagia su Quemadura total.
func _contagiar_quemadura() -> void:
	var dps: float = _estados.get_dps_quemadura()
	if dps <= 0.0 or not EstadoPartida.hay_reliquia(ReliquiaData.Efecto.COMBUSTION_CONTAGIOSA):
		return
	for nodo: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemigo := nodo as Enemy
		if enemigo != null and enemigo != self \
				and global_position.distance_to(enemigo.global_position) <= radio_contagio:
			enemigo.aplicar_quemadura(dps)


func _emitir_particulas_muerte() -> void:
	var particulas := ESCENA_PARTICULAS.instantiate() as ParticulasMuerte
	particulas.configurar(global_position, data.color, data.radio)
	Efectos.agregar(self, particulas)


func _draw() -> void:
	if _sprite != null:
		# Con sprite, los estados lo tiñen en vez de cambiar el color del disco.
		var tinte: Color = Color.WHITE
		if _estados.esta_congelado():
			tinte = tinte.lerp(COLOR_ESCARCHA, 0.6)
		if _estados.esta_petrificado():
			tinte = tinte.lerp(COLOR_PIEDRA, 0.8)
		_sprite.self_modulate = tinte
	# El cuerpo y sus anillos de estado siguen el paso (rebote/inclinación).
	aplicar_transform_cuerpo()
	if _sprite == null:
		var color_cuerpo: Color = data.color
		if _estados.esta_congelado():
			color_cuerpo = color_cuerpo.lerp(COLOR_ESCARCHA, 0.6)
		if _estados.esta_petrificado():
			color_cuerpo = color_cuerpo.lerp(COLOR_PIEDRA, 0.8)
		_dibujar_constructo(color_cuerpo)

	var stacks: int = _estados.get_stacks_quemadura()
	if stacks > 0:
		var brillo: Color = Color(COLOR_QUEMADURA.r * 1.6, COLOR_QUEMADURA.g * 1.6,
				COLOR_QUEMADURA.b * 1.6)
		draw_arc(Vector2.ZERO, data.radio + 2.0, 0.0, TAU, 24, brillo,
				1.5 + minf(stacks, 6) * 0.5)

	if _escudo > 0.0:
		var proporcion: float = _escudo / _escudo_maximo
		var grosor: float = 2.0 + 3.0 * proporcion
		if data.escudo_frontal and is_instance_valid(_target):
			# Restar la inclinación del paso: el escudo apunta siempre al Núcleo.
			var angulo: float = global_position.direction_to(_target.global_position).angle() \
					- _inclinacion
			var mitad: float = deg_to_rad(data.angulo_escudo * 0.5)
			draw_arc(Vector2.ZERO, data.radio + 6.0, angulo - mitad, angulo + mitad, 20,
					COLOR_ESCUDO, grosor)
		else:
			draw_arc(Vector2.ZERO, data.radio + 6.0, 0.0, TAU, 32, COLOR_ESCUDO, grosor)
	draw_set_transform(Vector2.ZERO)


## Transform del paso para dibujar el cuerpo (los Jefes lo usan para su corona).
func aplicar_transform_cuerpo() -> void:
	draw_set_transform(Vector2(0.0, -_rebote), _inclinacion,
			Vector2(1.0 + _aplastar, 1.0 - _aplastar))


# --- Constructo procedural (sin sprite) --------------------------------------

## Cuerpo oscuro mate + contorno neón HDR + núcleo que late, con una
## silueta por arquetipo (EnemigoData.forma) orientada hacia el objetivo.
func _dibujar_constructo(color_base: Color) -> void:
	var r: float = data.radio
	var neon: Color = _hdr(color_base, intensidad_neon)
	var latido: float = 0.5 + 0.5 * sin(_tiempo_vida * 5.0 + _fase_paso)
	var nucleo: Color = _hdr(color_base, intensidad_nucleo + latido * 0.8)
	# Vista 3/4: el constructo no rota hacia el objetivo, solo mira a un lado.
	var frente: float = PI if _mirando_izquierda else 0.0

	if data.forma == EnemigoData.Forma.ORBE:
		# Balas: sólidas y brillantes, tienen que leerse al instante.
		draw_circle(Vector2.ZERO, r, _hdr(color_base, 1.4))
		draw_circle(Vector2.ZERO, r * 0.55, Color(2.2, 2.2, 2.2))
		return

	var puntos: PackedVector2Array = _silueta(data.forma, r, frente)
	draw_colored_polygon(puntos, COLOR_CONSTRUCTO.lerp(color_base, 0.15))
	var contorno: PackedVector2Array = puntos.duplicate()
	contorno.append(puntos[0])
	draw_polyline(contorno, neon, grosor_contorno, true)

	match data.forma:
		EnemigoData.Forma.HEXAGONO:
			# Grietas de energía desde el núcleo hacia tres vértices.
			for i: int in 3:
				var hacia: Vector2 = Vector2.from_angle(frente + TAU * i / 3.0 + 0.3)
				draw_line(hacia * r * 0.3, hacia * r * 0.85, Color(neon, 0.75), 1.5, true)
		EnemigoData.Forma.TORRETA:
			# Cañón hacia el frente con lente brillante en la punta.
			var eje: Vector2 = Vector2.from_angle(frente)
			draw_line(eje * r * 0.7, eje * r * 1.7, neon, 2.5, true)
			draw_circle(eje * r * 1.7, 2.5, nucleo)
		EnemigoData.Forma.INVOCADOR:
			# Tres orbes que orbitan.
			for i: int in 3:
				var angulo: float = _tiempo_vida * 2.0 + TAU * i / 3.0
				draw_circle(Vector2.from_angle(angulo) * r * 1.45, 2.5, nucleo)
		EnemigoData.Forma.CENTINELA:
			# Placa interior: se lee como "blindado".
			draw_polyline(_cerrar(_poligono_regular(4, r * 0.62, frente + PI * 0.25)),
					Color(neon, 0.5), 1.0, true)

	var radio_nucleo: float = r * (0.22 if data.forma == EnemigoData.Forma.DARDO else 0.3)
	draw_circle(Vector2.ZERO, radio_nucleo * (1.0 + latido * 0.15), nucleo)


func _silueta(forma: EnemigoData.Forma, r: float, frente: float) -> PackedVector2Array:
	match forma:
		EnemigoData.Forma.DARDO:
			return _rotar(PackedVector2Array([Vector2(r * 1.3, 0.0), Vector2(-r * 0.85, r * 0.9),
					Vector2(-r * 0.35, 0.0), Vector2(-r * 0.85, -r * 0.9)]), frente)
		EnemigoData.Forma.ROMBO, EnemigoData.Forma.TORRETA:
			return _rotar(PackedVector2Array([Vector2(r * 1.15, 0.0), Vector2(0.0, r * 0.85),
					Vector2(-r * 1.0, 0.0), Vector2(0.0, -r * 0.85)]), frente)
		EnemigoData.Forma.HEXAGONO:
			return _poligono_regular(6, r * 1.08, frente)
		EnemigoData.Forma.CENTINELA:
			return _poligono_regular(4, r * 1.15, frente + PI * 0.25)
		EnemigoData.Forma.INVOCADOR:
			return _poligono_regular(5, r * 1.08, frente)
		EnemigoData.Forma.OCTOGONO:
			return _poligono_regular(8, r, frente + TAU / 16.0)
	return _poligono_regular(16, r, 0.0)


static func _poligono_regular(lados: int, radio: float, angulo: float) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for i: int in lados:
		puntos.append(Vector2.from_angle(angulo + TAU * i / lados) * radio)
	return puntos


static func _rotar(puntos: PackedVector2Array, angulo: float) -> PackedVector2Array:
	var resultado := PackedVector2Array()
	for punto: Vector2 in puntos:
		resultado.append(punto.rotated(angulo))
	return resultado


static func _cerrar(puntos: PackedVector2Array) -> PackedVector2Array:
	var resultado: PackedVector2Array = puntos.duplicate()
	resultado.append(puntos[0])
	return resultado


static func _hdr(color: Color, intensidad: float) -> Color:
	return Color(color.r * intensidad, color.g * intensidad, color.b * intensidad, color.a)
