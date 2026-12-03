class_name NucleoData
extends Resource
## Un Núcleo jugable: vida base, bonus elementales, color y runas con las que
## empieza la partida. Se elige en el menú antes de cada run.

@export var id: StringName = &""
@export var nombre: String = "Núcleo"
@export_multiline var descripcion: String = ""
@export var color: Color = Color(0.3, 0.8, 1.0)
@export var vida_base: int = 100

@export_group("Bonus de daño por elemento")
## 0.2 = +20% de daño a las runas de ese elemento (se suma a los modificadores).
@export var bonus_fuego: float = 0.0
@export var bonus_hielo: float = 0.0
@export var bonus_rayo: float = 0.0
@export var bonus_arcano: float = 0.0

@export_group("Inicio de partida")
## Se colocan desde la ranura 0; puede tener huecos (<empty>).
@export var runas_iniciales: Array[RunaData] = []

@export_group("Desbloqueo")
@export var desbloqueado_por_defecto: bool = false
@export var costo_desbloqueo: int = 100


## {RunaData.Elemento: bonus}. Solo incluye los elementos con bonus.
func get_bonus_por_elemento() -> Dictionary:
	var bonus: Dictionary = {}
	var valores: Array[float] = [bonus_fuego, bonus_hielo, bonus_rayo, bonus_arcano]
	var elementos: Array = [RunaData.Elemento.FUEGO, RunaData.Elemento.HIELO,
			RunaData.Elemento.RAYO, RunaData.Elemento.ARCANO]
	for i: int in valores.size():
		if not is_zero_approx(valores[i]):
			bonus[elementos[i]] = valores[i]
	return bonus


func describir_bonus() -> String:
	var partes: PackedStringArray = []
	var bonus: Dictionary = get_bonus_por_elemento()
	for elemento: int in bonus:
		partes.append("%+d%% daño de %s" % [roundi(bonus[elemento] * 100.0),
				String(RunaData.Elemento.keys()[elemento]).capitalize()])
	return "Sin bonus elemental" if partes.is_empty() else ", ".join(partes)
