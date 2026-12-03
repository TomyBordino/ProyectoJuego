class_name EstadosComponent
extends Node
## Estados alterados de un enemigo:
##
## - Quemadura (Fuego): cada golpe agrega un stack de DPS
##   (porcentaje del daño del golpe). Los stacks se suman.
## - Escarcha (Hielo): -40% de velocidad durante 3 s (se refresca).
## - Sobrecarga (Rayo sobre un enemigo con Escarcha): consume la escarcha y
##   avisa al dueño para que detone (reacción elemental).
##
## El componente solo calcula; el enemigo aplica el daño y la detonación.

signal estados_cambiados
## `reparto`: {RunaInstancia: fracción} de quién aplicó cada carga (medidor de daño).
signal danio_periodico(cantidad: int, reparto: Dictionary)

@export_group("Quemadura")
## DPS de cada stack = daño del golpe de fuego × este porcentaje.
@export var porcentaje_quemadura: float = 0.3
@export var duracion_quemadura: float = 3.0
@export var max_stacks_quemadura: int = 10
@export var intervalo_tick: float = 0.5

@export_group("Escarcha")
@export_range(0.0, 1.0, 0.05) var reduccion_velocidad: float = 0.4
@export var duracion_escarcha: float = 3.0

var _quemadura_dps: Array[float] = []
var _quemadura_restante: Array[float] = []
var _quemadura_fuente: Array[RunaInstancia] = [] ## null = sin dueño (contagio).
var _tick_restante: float = 0.0
var _danio_acumulado: float = 0.0
var _escarcha_restante: float = 0.0
var _petrificado_restante: float = 0.0
var _inmunidad_petrificacion: float = 0.0

@export_group("Petrificación (Sinergia Hielo 4)")
@export var duracion_petrificacion: float = 1.5
## Tras petrificarse no puede volver a hacerlo durante este tiempo.
@export var inmunidad_petrificacion: float = 4.0


func _physics_process(delta: float) -> void:
	_actualizar_escarcha(delta)
	_actualizar_quemadura(delta)
	_actualizar_petrificacion(delta)


## Aplica el efecto del elemento del golpe. Devuelve true si el golpe
## provoca una Sobrecarga.
func aplicar_impacto(danio: Danio) -> bool:
	if danio.es_reaccion:
		return false
	match danio.elemento:
		RunaData.Elemento.FUEGO:
			# Sinergia Fuego 2: la quemadura hace +50%.
			var bonus_fuego: float = 1.5 if SinergiaManager.activa(RunaData.Elemento.FUEGO, 2) else 1.0
			agregar_quemadura(danio.cantidad * porcentaje_quemadura * bonus_fuego, danio.fuente)
		RunaData.Elemento.HIELO:
			# Sinergia Hielo 4: Hielo sobre un enemigo YA congelado lo petrifica.
			if esta_congelado() and SinergiaManager.activa(RunaData.Elemento.HIELO, 4):
				petrificar()
			aplicar_escarcha()
		RunaData.Elemento.RAYO:
			if esta_congelado():
				_escarcha_restante = 0.0
				estados_cambiados.emit()
				return true
			# Reliquia Conductor Criogénico: el rayo puede congelar.
			if randf() < EstadoPartida.valor_reliquia(ReliquiaData.Efecto.RAYO_CONGELA):
				_escarcha_restante = duracion_escarcha
				estados_cambiados.emit()
	return false


## Escarcha sin daño (Nova Glacial). Renueva la duración.
## Sinergia Hielo 2: dura +50%.
func aplicar_escarcha() -> void:
	var bonus: float = 1.5 if SinergiaManager.activa(RunaData.Elemento.HIELO, 2) else 1.0
	_escarcha_restante = maxf(_escarcha_restante, duracion_escarcha * bonus)
	estados_cambiados.emit()


## Inmóvil (y sin atacar) durante `duracion_petrificacion`.
func petrificar() -> bool:
	if _inmunidad_petrificacion > 0.0 or esta_petrificado():
		return false
	_petrificado_restante = duracion_petrificacion
	_inmunidad_petrificacion = duracion_petrificacion + inmunidad_petrificacion
	estados_cambiados.emit()
	return true


func esta_petrificado() -> bool:
	return _petrificado_restante > 0.0


func _actualizar_petrificacion(delta: float) -> void:
	_inmunidad_petrificacion = maxf(_inmunidad_petrificacion - delta, 0.0)
	if _petrificado_restante <= 0.0:
		return
	_petrificado_restante -= delta
	if _petrificado_restante <= 0.0:
		_petrificado_restante = 0.0
		estados_cambiados.emit()


func esta_congelado() -> bool:
	return _escarcha_restante > 0.0


## true si tiene Quemadura o Escarcha (para bonus condicionales).
func tiene_estado_alterado() -> bool:
	return esta_congelado() or not _quemadura_dps.is_empty()


func get_multiplicador_velocidad() -> float:
	if esta_petrificado():
		return 0.0
	return 1.0 - reduccion_velocidad if esta_congelado() else 1.0


func get_stacks_quemadura() -> int:
	return _quemadura_dps.size()


func get_dps_quemadura() -> float:
	var total: float = 0.0
	for dps: float in _quemadura_dps:
		total += dps
	return total


func agregar_quemadura(dps: float, fuente: RunaInstancia = null) -> void:
	if dps <= 0.0:
		return
	if _quemadura_dps.size() >= max_stacks_quemadura:
		_quemadura_dps.remove_at(0) # Reemplaza el stack más viejo.
		_quemadura_restante.remove_at(0)
		_quemadura_fuente.remove_at(0)
	if _quemadura_dps.is_empty():
		_tick_restante = intervalo_tick
	_quemadura_dps.append(dps)
	_quemadura_restante.append(duracion_quemadura)
	_quemadura_fuente.append(fuente)
	estados_cambiados.emit()


func _actualizar_escarcha(delta: float) -> void:
	if _escarcha_restante <= 0.0:
		return
	_escarcha_restante -= delta
	if _escarcha_restante <= 0.0:
		_escarcha_restante = 0.0
		estados_cambiados.emit()


## Qué fracción de la quemadura actual aportó cada runa.
func _get_reparto_quemadura() -> Dictionary:
	var reparto: Dictionary = {}
	var total: float = get_dps_quemadura()
	if total <= 0.0:
		return reparto
	for i: int in _quemadura_dps.size():
		var fuente: RunaInstancia = _quemadura_fuente[i]
		if fuente != null:
			reparto[fuente] = float(reparto.get(fuente, 0.0)) + _quemadura_dps[i] / total
	return reparto


func _actualizar_quemadura(delta: float) -> void:
	if _quemadura_dps.is_empty():
		return

	_tick_restante -= delta
	if _tick_restante <= 0.0:
		_tick_restante += intervalo_tick
		_danio_acumulado += get_dps_quemadura() * intervalo_tick
		var entero: int = floori(_danio_acumulado)
		if entero > 0:
			_danio_acumulado -= entero
			danio_periodico.emit(entero, _get_reparto_quemadura())

	for i: int in range(_quemadura_dps.size() - 1, -1, -1):
		_quemadura_restante[i] -= delta
		if _quemadura_restante[i] <= 0.0:
			_quemadura_dps.remove_at(i)
			_quemadura_restante.remove_at(i)
			_quemadura_fuente.remove_at(i)
	if _quemadura_dps.is_empty():
		_danio_acumulado = 0.0
		estados_cambiados.emit()
