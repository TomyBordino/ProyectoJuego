class_name NucleoStats
extends RefCounted
## Estadísticas globales del Núcleo durante la partida. Se mejoran en la
## tienda (MEJORA_NUCLEO / DESBLOQUEAR_RANURA) y afectan a todo el build:
##   - poder_arcano: multiplicador de daño de TODAS las runas (1.0 = normal).
##   - celeridad: reducción de recarga de todas las runas (0.1 = -10%).
##   - escudo_maximo: escudo que absorbe daño antes que la vida; se recarga
##     entre oleadas y lentamente si el Núcleo no recibe golpes.
##   - armadura: daño plano que se resta a cada golpe recibido (mín. 1).
##   - suerte: mejora la rareza de las ofertas de la tienda.
##   - ranuras_desbloqueadas: ranuras del anillo (4..8).
##   - bonus_prob_critico / bonus_danio_critico: se SUMAN a la probabilidad
##     y al multiplicador crítico de cada runa (Maestría "Precisión").

signal cambiadas

enum Estadistica { PODER_ARCANO, CELERIDAD, ESCUDO_MAXIMO, ARMADURA, SUERTE }

const RANURAS_MINIMAS: int = 4
const RANURAS_MAXIMAS: int = 8
## La recarga nunca baja de x0.4 por celeridad.
const CELERIDAD_MAXIMA: float = 0.6

var poder_arcano: float = 1.0
var celeridad: float = 0.0
var escudo_maximo: int = 0
var armadura: int = 0
var suerte: float = 0.0
var ranuras_desbloqueadas: int = RANURAS_MINIMAS
var bonus_prob_critico: float = 0.0
var bonus_danio_critico: float = 0.0


func get_multiplicador_danio() -> float:
	return maxf(poder_arcano, 0.1)


func get_multiplicador_cooldown() -> float:
	return 1.0 - clampf(celeridad, 0.0, CELERIDAD_MAXIMA)


func puede_desbloquear_ranura() -> bool:
	return ranuras_desbloqueadas < RANURAS_MAXIMAS


func desbloquear_ranura() -> bool:
	if not puede_desbloquear_ranura():
		return false
	ranuras_desbloqueadas += 1
	cambiadas.emit()
	return true


func set_ranuras(cantidad: int) -> void:
	ranuras_desbloqueadas = clampi(cantidad, RANURAS_MINIMAS, RANURAS_MAXIMAS)
	cambiadas.emit()


func aplicar_bono_critico(probabilidad: float, danio: float) -> void:
	bonus_prob_critico += probabilidad
	bonus_danio_critico += danio
	cambiadas.emit()


## Suma `valor` a la estadística (los porcentajes van como 0.1 = 10%).
func aplicar_bono(estadistica: Estadistica, valor: float) -> void:
	match estadistica:
		Estadistica.PODER_ARCANO:
			poder_arcano += valor
		Estadistica.CELERIDAD:
			celeridad = minf(celeridad + valor, CELERIDAD_MAXIMA)
		Estadistica.ESCUDO_MAXIMO:
			escudo_maximo += roundi(valor)
		Estadistica.ARMADURA:
			armadura += roundi(valor)
		Estadistica.SUERTE:
			suerte += valor
	cambiadas.emit()


static func nombre_de(estadistica: Estadistica) -> String:
	match estadistica:
		Estadistica.PODER_ARCANO:
			return "Poder Arcano"
		Estadistica.CELERIDAD:
			return "Celeridad"
		Estadistica.ESCUDO_MAXIMO:
			return "Escudo"
		Estadistica.ARMADURA:
			return "Armadura"
		Estadistica.SUERTE:
			return "Suerte"
	return "?"


## Texto del bono: "+12% daño de runas", "+2 armadura"...
static func describir_bono(estadistica: Estadistica, valor: float) -> String:
	match estadistica:
		Estadistica.PODER_ARCANO:
			return "+%d%% daño de todas las runas" % roundi(valor * 100.0)
		Estadistica.CELERIDAD:
			return "-%d%% recarga de todas las runas" % roundi(valor * 100.0)
		Estadistica.ESCUDO_MAXIMO:
			return "+%d escudo máximo" % roundi(valor)
		Estadistica.ARMADURA:
			return "+%d armadura (daño recibido por golpe)" % roundi(valor)
		Estadistica.SUERTE:
			return "+%d%% suerte (ofertas más raras)" % roundi(valor * 100.0)
	return ""


## Resumen corto para la tienda.
func describir() -> String:
	return "Poder x%.2f · Celeridad %d%% · Escudo %d · Armadura %d · Suerte %d%% · Ranuras %d/%d" % [
		poder_arcano, roundi(celeridad * 100.0), escudo_maximo, armadura,
		roundi(suerte * 100.0), ranuras_desbloqueadas, RANURAS_MAXIMAS]
