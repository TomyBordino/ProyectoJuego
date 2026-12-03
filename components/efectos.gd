class_name Efectos
extends RefCounted
## Utilidades para efectos visuales desacoplados de la escena.
##
## Los efectos (números, partículas, explosiones) se agregan al nodo del
## grupo "capa_efectos" (en Main), así sobreviven a quien los crea (p. ej.
## un enemigo que muere en el mismo frame).

const GRUPO_CAPA: StringName = &"capa_efectos"
const GRUPO_CAMARA: StringName = &"camara_principal"


static func agregar(contexto: Node, efecto: Node) -> void:
	var arbol: SceneTree = contexto.get_tree()
	var capa: Node = arbol.get_first_node_in_group(GRUPO_CAPA)
	if capa == null:
		capa = arbol.current_scene
	capa.add_child(efecto)


static func sacudir_camara(contexto: Node, intensidad: float, duracion: float) -> void:
	contexto.get_tree().call_group(GRUPO_CAMARA, &"sacudir_camara", intensidad, duracion)
