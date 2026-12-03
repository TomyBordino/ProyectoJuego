class_name GlifoMejoraData
extends Resource
## Glifo de habilidad: se compra en la tienda y se graba sobre UNA runa
## ACTIVA equipada (RunaInstancia), modificándola para siempre. Cada runa
## admite hasta RunaInstancia.MAX_GLIFOS glifos. Se conservan al fusionar.

@export var id: String = ""
@export var nombre: String = "Glifo"
@export_multiline var descripcion: String = ""
@export var color: Color = Color(0.4, 1.0, 0.7)
@export var costo: int = 50

@export_group("Efecto sobre la runa")
## 0.3 = +30% de daño (se suma a los % de los modificadores).
@export var bonus_danio_porcentaje: float = 0.0
## -0.2 = -20% de recarga.
@export var bonus_cooldown_porcentaje: float = 0.0
@export var bonus_proyectiles: int = 0
@export var bonus_rebotes: int = 0
@export var bonus_perforacion: int = 0
@export var bonus_probabilidad_critico: float = 0.0
## 0.2 = +20% de alcance.
@export var bonus_alcance_porcentaje: float = 0.0


func aplicar(stats: EstadisticasHechizo) -> void:
	stats.multiplicador_danio += bonus_danio_porcentaje
	stats.multiplicador_cooldown += bonus_cooldown_porcentaje
	stats.cantidad_proyectiles = maxi(stats.cantidad_proyectiles + bonus_proyectiles, 1)
	stats.rebotes = maxi(stats.rebotes + bonus_rebotes, 0)
	stats.perforacion = maxi(stats.perforacion + bonus_perforacion, 0)
	stats.probabilidad_critico = clampf(stats.probabilidad_critico + bonus_probabilidad_critico,
			0.0, 1.0)
	stats.alcance *= 1.0 + bonus_alcance_porcentaje
