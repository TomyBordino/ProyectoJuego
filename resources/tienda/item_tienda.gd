class_name ItemTienda
extends RefCounted
## Una oferta de la tienda. Según `tipo` usa uno de sus campos:
##   RUNA               -> runa (RunaData plantilla)
##   MEJORA_NUCLEO      -> mejora (MejoraNucleoData) + rareza
##   GLIFO_HABILIDAD    -> glifo (GlifoMejoraData)
##   DESBLOQUEAR_RANURA -> sin datos: +1 ranura del anillo

enum TipoItemTienda { RUNA, MEJORA_NUCLEO, GLIFO_HABILIDAD, DESBLOQUEAR_RANURA }
enum Rareza { COMUN, RARA, EPICA }

## Precio de la ranura: base + incremento por cada ranura ya desbloqueada
## por encima de 4.
const COSTO_RANURA_BASE: int = 60
const COSTO_RANURA_INCREMENTO: int = 40

var tipo: TipoItemTienda = TipoItemTienda.RUNA
var runa: RunaData = null
var mejora: MejoraNucleoData = null
var rareza: Rareza = Rareza.COMUN
var glifo: GlifoMejoraData = null
## Para DESBLOQUEAR_RANURA (depende de cuántas tenés al generarla).
var costo_ranura: int = COSTO_RANURA_BASE


static func de_runa(p_runa: RunaData) -> ItemTienda:
	var item := ItemTienda.new()
	item.tipo = TipoItemTienda.RUNA
	item.runa = p_runa
	return item


static func de_mejora(p_mejora: MejoraNucleoData, p_rareza: Rareza) -> ItemTienda:
	var item := ItemTienda.new()
	item.tipo = TipoItemTienda.MEJORA_NUCLEO
	item.mejora = p_mejora
	item.rareza = p_rareza
	return item


static func de_glifo(p_glifo: GlifoMejoraData) -> ItemTienda:
	var item := ItemTienda.new()
	item.tipo = TipoItemTienda.GLIFO_HABILIDAD
	item.glifo = p_glifo
	return item


static func de_ranura(ranuras_actuales: int) -> ItemTienda:
	var item := ItemTienda.new()
	item.tipo = TipoItemTienda.DESBLOQUEAR_RANURA
	item.costo_ranura = COSTO_RANURA_BASE \
			+ COSTO_RANURA_INCREMENTO * maxi(ranuras_actuales - NucleoStats.RANURAS_MINIMAS, 0)
	return item


# --- Rareza ------------------------------------------------------------------

static func multiplicador_bono(p_rareza: Rareza) -> float:
	match p_rareza:
		Rareza.RARA:
			return 1.75
		Rareza.EPICA:
			return 2.75
	return 1.0


static func multiplicador_costo(p_rareza: Rareza) -> float:
	match p_rareza:
		Rareza.RARA:
			return 1.6
		Rareza.EPICA:
			return 2.4
	return 1.0


static func nombre_rareza(p_rareza: Rareza) -> String:
	match p_rareza:
		Rareza.RARA:
			return "Rara"
		Rareza.EPICA:
			return "Épica"
	return "Común"


static func color_rareza(p_rareza: Rareza) -> Color:
	match p_rareza:
		Rareza.RARA:
			return Color(0.35, 0.6, 1.0)
		Rareza.EPICA:
			return Color(0.75, 0.4, 1.0)
	return Color(0.75, 0.75, 0.8)


## Tirada de rareza. `suerte` (0.0+) mueve probabilidad de Común a Rara/Épica:
## base 70/25/5; con suerte 1.0 queda 35/40/25 aprox.
static func tirar_rareza(suerte: float) -> Rareza:
	var peso_epica: float = 5.0 + 20.0 * suerte
	var peso_rara: float = 25.0 + 15.0 * suerte
	var peso_comun: float = maxf(70.0 - 35.0 * suerte, 10.0)
	var tirada: float = randf() * (peso_comun + peso_rara + peso_epica)
	if tirada < peso_epica:
		return Rareza.EPICA
	if tirada < peso_epica + peso_rara:
		return Rareza.RARA
	return Rareza.COMUN


# --- Datos para la tarjeta -------------------------------------------------

func get_costo() -> int:
	match tipo:
		TipoItemTienda.RUNA:
			return runa.costo
		TipoItemTienda.MEJORA_NUCLEO:
			return roundi(mejora.costo_base * multiplicador_costo(rareza))
		TipoItemTienda.GLIFO_HABILIDAD:
			return glifo.costo
		TipoItemTienda.DESBLOQUEAR_RANURA:
			return costo_ranura
	return 0


func get_nombre() -> String:
	match tipo:
		TipoItemTienda.RUNA:
			return runa.nombre
		TipoItemTienda.MEJORA_NUCLEO:
			return mejora.nombre
		TipoItemTienda.GLIFO_HABILIDAD:
			return glifo.nombre
		TipoItemTienda.DESBLOQUEAR_RANURA:
			return "Ranura Adicional"
	return ""


func get_color() -> Color:
	match tipo:
		TipoItemTienda.RUNA:
			return runa.get_color()
		TipoItemTienda.MEJORA_NUCLEO:
			return color_rareza(rareza)
		TipoItemTienda.GLIFO_HABILIDAD:
			return glifo.color
	return Color(1.0, 0.85, 0.4)


func get_subtitulo() -> String:
	match tipo:
		TipoItemTienda.RUNA:
			return ("Runa Activa · %s" % runa.get_nombre_elemento()) if runa.es_activa() \
					else "Runa Modificador"
		TipoItemTienda.MEJORA_NUCLEO:
			return "Mejora del Núcleo · %s" % nombre_rareza(rareza)
		TipoItemTienda.GLIFO_HABILIDAD:
			return "Glifo de Habilidad"
		TipoItemTienda.DESBLOQUEAR_RANURA:
			return "Núcleo"
	return ""


func get_descripcion() -> String:
	match tipo:
		TipoItemTienda.RUNA:
			return runa.descripcion
		TipoItemTienda.MEJORA_NUCLEO:
			return mejora.describir(rareza)
		TipoItemTienda.GLIFO_HABILIDAD:
			return glifo.descripcion + "\nSe graba sobre una runa ACTIVA equipada."
		TipoItemTienda.DESBLOQUEAR_RANURA:
			return "Agrega una ranura al anillo del Núcleo (máx. %d)." % NucleoStats.RANURAS_MAXIMAS
	return ""
