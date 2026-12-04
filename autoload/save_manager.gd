extends Node
## Autoload "SaveManager": meta-progresión persistente entre partidas.
##
## Guarda en user://save_data.json (en Windows:
## %APPDATA%/Godot/app_userdata/Core Defense/save_data.json).
##
## El JSON solo guarda IDs y niveles; las reglas (costos, valores, núcleos)
## viven en CatalogoMeta. Al cargar se valida todo contra el catálogo, así un
## guardado viejo o editado a mano no rompe el juego.

signal datos_cambiados

const RUTA_GUARDADO: String = "user://save_data.json"
## v2: nivel/XP de cuenta y mejoras sin tope (los guardados v1 se leen igual).
const VERSION_GUARDADO: int = 2
const CATALOGO: CatalogoMeta = preload("res://resources/meta/catalogo_meta.tres")

## IDs de mejoras que lee la partida (ver Main._aplicar_meta_progresion).
const MEJORA_VIDA: StringName = &"vida_maxima_extra"
const MEJORA_ESENCIA: StringName = &"esencia_inicial"
const MEJORA_RANURAS: StringName = &"ranuras_iniciales"
const MEJORA_SUERTE: StringName = &"suerte_tienda"
const MEJORA_XP: StringName = &"multiplicador_xp"
const MEJORA_INTERES: StringName = &"interes_economico"

## Nivel de cuenta: XP necesaria para pasar del nivel N al N+1.
const XP_CUENTA_BASE: float = 100.0
const EXPONENTE_XP_CUENTA: float = 1.35
## Fragmentos de regalo por cada nivel de cuenta que se sube.
const FRAGMENTOS_POR_NIVEL_CUENTA: int = 10

## Fragmentos al terminar = oleada alcanzada × este valor.
const FRAGMENTOS_POR_OLEADA: int = 5

var fragmentos_arcanos: int = 0
var mejoras_permanentes: Dictionary = {} ## StringName id -> int nivel
var nucleos_desbloqueados: Array[String] = []
var mejor_oleada: int = 0
## Meta-progresión incremental: la XP de cada partida se acumula en la cuenta.
var nivel_cuenta: int = 1
var xp_cuenta: float = 0.0
## Resultado de la última partida (para la pantalla de fin): niveles de
## cuenta subidos y XP aportada.
var ultimos_niveles_cuenta: int = 0
var ultima_xp_cuenta: float = 0.0
var partidas_jugadas: int = 0
## Núcleo elegido en el menú (se guarda como "último usado").
var nucleo_seleccionado: StringName = &"estandar"


func _ready() -> void:
	cargar()


# --- Guardado ----------------------------------------------------------------

func cargar() -> void:
	_restablecer_valores_por_defecto()
	if not FileAccess.file_exists(RUTA_GUARDADO):
		guardar()
		return

	var archivo := FileAccess.open(RUTA_GUARDADO, FileAccess.READ)
	if archivo == null:
		push_warning("SaveManager: no se pudo abrir el guardado (%s)." % FileAccess.get_open_error())
		return
	var datos: Variant = JSON.parse_string(archivo.get_as_text())
	archivo.close()

	if typeof(datos) != TYPE_DICTIONARY:
		push_warning("SaveManager: guardado corrupto; se respalda y se empieza de cero.")
		DirAccess.rename_absolute(RUTA_GUARDADO, RUTA_GUARDADO + ".corrupto")
		guardar()
		return
	_cargar_desde_diccionario(datos)
	datos_cambiados.emit()


func guardar() -> bool:
	var archivo := FileAccess.open(RUTA_GUARDADO, FileAccess.WRITE)
	if archivo == null:
		push_error("SaveManager: no se pudo guardar (%s)." % FileAccess.get_open_error())
		return false
	archivo.store_string(JSON.stringify(_a_diccionario(), "\t"))
	archivo.close()
	return true


## Para depurar o un botón de "Reiniciar progreso".
func borrar_progreso() -> void:
	_restablecer_valores_por_defecto()
	guardar()
	datos_cambiados.emit()


# --- Fragmentos y partidas ---------------------------------------------------

func calcular_fragmentos(oleada_alcanzada: int) -> int:
	return maxi(oleada_alcanzada, 0) * FRAGMENTOS_POR_OLEADA


## Llamar una vez al terminar la partida. Devuelve los fragmentos ganados
## (incluye el regalo por cada nivel de cuenta subido).
func registrar_fin_partida(oleada_alcanzada: int, xp_partida: float = 0.0) -> int:
	var ganados: int = calcular_fragmentos(oleada_alcanzada)
	var niveles: int = sumar_xp_cuenta(xp_partida)
	ganados += niveles * FRAGMENTOS_POR_NIVEL_CUENTA
	fragmentos_arcanos += ganados
	mejor_oleada = maxi(mejor_oleada, oleada_alcanzada)
	partidas_jugadas += 1
	guardar()
	datos_cambiados.emit()
	return ganados


# --- Nivel de cuenta ----------------------------------------------------------

static func xp_para_nivel_cuenta(nivel: int) -> float:
	return floorf(XP_CUENTA_BASE * pow(float(nivel), EXPONENTE_XP_CUENTA))


## Suma XP a la cuenta; devuelve cuántos niveles subió. No guarda.
func sumar_xp_cuenta(cantidad: float) -> int:
	var niveles: int = 0
	xp_cuenta += maxf(cantidad, 0.0)
	while xp_cuenta >= xp_para_nivel_cuenta(nivel_cuenta):
		xp_cuenta -= xp_para_nivel_cuenta(nivel_cuenta)
		nivel_cuenta += 1
		niveles += 1
	ultimos_niveles_cuenta = niveles
	ultima_xp_cuenta = maxf(cantidad, 0.0)
	return niveles


## Interés de fin de oleada (mejora "Interés Arcano"), con tope del 20%.
func get_porcentaje_interes() -> float:
	return minf(get_valor_mejora(MEJORA_INTERES), 0.2)


# --- Mejoras permanentes -------------------------------------------------------

func get_nivel_mejora(id: StringName) -> int:
	return int(mejoras_permanentes.get(id, 0))


## Valor total acumulado de la mejora (nivel × valor_por_nivel).
func get_valor_mejora(id: StringName) -> float:
	var mejora: MejoraPermanenteData = CATALOGO.get_mejora(id)
	return mejora.get_valor(get_nivel_mejora(id)) if mejora != null else 0.0


## -1 si ya está al máximo.
func get_costo_siguiente_nivel(id: StringName) -> int:
	var mejora: MejoraPermanenteData = CATALOGO.get_mejora(id)
	return mejora.get_costo(get_nivel_mejora(id)) if mejora != null else -1


## Compra un nivel y guarda automáticamente.
func comprar_mejora(id: StringName) -> bool:
	var costo: int = get_costo_siguiente_nivel(id)
	if costo < 0 or fragmentos_arcanos < costo:
		return false
	fragmentos_arcanos -= costo
	mejoras_permanentes[id] = get_nivel_mejora(id) + 1
	guardar()
	datos_cambiados.emit()
	return true


# --- Núcleos -----------------------------------------------------------------

func esta_desbloqueado(id: StringName) -> bool:
	return String(id) in nucleos_desbloqueados


## Desbloquea pagando fragmentos y guarda automáticamente.
func desbloquear_nucleo(id: StringName) -> bool:
	var nucleo: NucleoData = CATALOGO.get_nucleo(id)
	if nucleo == null or esta_desbloqueado(id) or fragmentos_arcanos < nucleo.costo_desbloqueo:
		return false
	fragmentos_arcanos -= nucleo.costo_desbloqueo
	nucleos_desbloqueados.append(String(id))
	guardar()
	datos_cambiados.emit()
	return true


func seleccionar_nucleo(id: StringName) -> void:
	if esta_desbloqueado(id):
		nucleo_seleccionado = id
		guardar()


func get_nucleo_seleccionado() -> NucleoData:
	var nucleo: NucleoData = CATALOGO.get_nucleo(nucleo_seleccionado)
	return nucleo if nucleo != null else CATALOGO.nucleos[0]


# --- Serialización -----------------------------------------------------------

func _restablecer_valores_por_defecto() -> void:
	fragmentos_arcanos = 0
	mejoras_permanentes = {}
	mejor_oleada = 0
	partidas_jugadas = 0
	nivel_cuenta = 1
	xp_cuenta = 0.0
	nucleos_desbloqueados.clear()
	for nucleo: NucleoData in CATALOGO.nucleos:
		if nucleo.desbloqueado_por_defecto:
			nucleos_desbloqueados.append(String(nucleo.id))
	nucleo_seleccionado = StringName(nucleos_desbloqueados[0]) \
			if not nucleos_desbloqueados.is_empty() else &"estandar"


func _a_diccionario() -> Dictionary:
	var mejoras: Dictionary = {}
	for id: StringName in mejoras_permanentes:
		mejoras[String(id)] = mejoras_permanentes[id]
	return {
		"version": VERSION_GUARDADO,
		"fragmentos_arcanos": fragmentos_arcanos,
		"mejoras_permanentes": mejoras,
		"nucleos_desbloqueados": nucleos_desbloqueados,
		"mejor_oleada": mejor_oleada,
		"partidas_jugadas": partidas_jugadas,
		"nivel_cuenta": nivel_cuenta,
		"xp_cuenta": xp_cuenta,
		"ultimo_nucleo": String(nucleo_seleccionado),
	}


## JSON devuelve todos los números como float: se convierten a int y se
## descarta lo que no exista en el catálogo.
func _cargar_desde_diccionario(datos: Dictionary) -> void:
	fragmentos_arcanos = maxi(int(datos.get("fragmentos_arcanos", 0)), 0)
	mejor_oleada = maxi(int(datos.get("mejor_oleada", 0)), 0)
	partidas_jugadas = maxi(int(datos.get("partidas_jugadas", 0)), 0)
	nivel_cuenta = maxi(int(datos.get("nivel_cuenta", 1)), 1)
	xp_cuenta = maxf(float(datos.get("xp_cuenta", 0.0)), 0.0)

	var mejoras: Variant = datos.get("mejoras_permanentes", {})
	if mejoras is Dictionary:
		for clave: Variant in mejoras:
			var id := StringName(str(clave))
			var mejora: MejoraPermanenteData = CATALOGO.get_mejora(id)
			if mejora != null:
				mejoras_permanentes[id] = mejora.limitar_nivel(int(mejoras[clave]))

	var nucleos: Variant = datos.get("nucleos_desbloqueados", [])
	if nucleos is Array:
		for valor: Variant in nucleos:
			var id: String = str(valor)
			if CATALOGO.get_nucleo(StringName(id)) != null and not id in nucleos_desbloqueados:
				nucleos_desbloqueados.append(id)

	var ultimo := StringName(str(datos.get("ultimo_nucleo", "")))
	if esta_desbloqueado(ultimo):
		nucleo_seleccionado = ultimo
