shader_type canvas_item;
// Energía del Núcleo: cristal central, ondas concéntricas que salen hacia
// afuera y un anillo rúnico punteado que gira. Se dibuja sobre un ColorRect
// cuadrado (usa UV 0..1); todo lo que está fuera del círculo es transparente.
//
// `factor_sobrecarga` 0 -> 1 (Pulso de Sobrecarga): mezcla hacia
// `color_sobrecarga`, acelera el flujo y sube la emisión HDR.
//
// La fase de la animación (`fase`) la integra GDScript (EnergiaNucleoVisual)
// en lugar de usar TIME * velocidad: si la velocidad cambia con TIME grande,
// TIME * velocidad pega un salto y las ondas "teletransportan".

uniform vec4 color_primario : source_color = vec4(0.3, 0.8, 1.0, 1.0);
uniform vec4 color_sobrecarga : source_color = vec4(1.0, 0.75, 0.25, 1.0);
uniform float factor_sobrecarga : hint_range(0.0, 1.0) = 0.0;

// Avanza en segundos "de flujo" (ver EnergiaNucleoVisual). Sin script,
// dejarlo en 0 y activar `usar_time`.
uniform float fase = 0.0;
uniform bool usar_time = false;
uniform float velocidad_respaldo = 0.6;

// Radio del cristal en UV (0..1 desde el centro hasta el borde del rect).
uniform float radio_cristal : hint_range(0.05, 0.95) = 0.55;
uniform float radio_anillo : hint_range(0.05, 1.0) = 0.82;
uniform float cantidad_ondas = 3.0;
uniform float cantidad_runas = 12.0;

uniform float emision_base = 1.3;
uniform float emision_sobrecarga = 3.5;
// 1 = vida llena; con poca vida el Núcleo se apaga (hasta 45%).
uniform float vida : hint_range(0.0, 1.0) = 1.0;
// Destello blanco al recibir daño.
uniform float destello : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0; // -1..1, centro en 0.
	float r = length(p);
	float angulo = atan(p.y, p.x);
	float s = factor_sobrecarga;
	float t = usar_time ? TIME * velocidad_respaldo : fase;

	// 1) Cristal: disco con centro casi blanco y facetas que laten.
	float cristal = 1.0 - smoothstep(radio_cristal * 0.82, radio_cristal, r);
	float facetas = 0.85 + 0.15 * sin(angulo * 6.0 + t * 1.5);
	float corazon = 1.0 - smoothstep(0.0, radio_cristal * 0.6, r);

	// 2) Ondas concéntricas que nacen en el cristal y viajan hacia afuera.
	float distancia_afuera = (r - radio_cristal) / max(1.0 - radio_cristal, 0.001);
	float onda = 0.5 + 0.5 * sin((distancia_afuera * cantidad_ondas - t) * 6.2831853);
	onda = pow(onda, mix(10.0, 5.0, s)); // Más gruesas en Sobrecarga.
	float mascara_ondas = smoothstep(radio_cristal * 0.95, radio_cristal * 1.1, r)
			* (1.0 - smoothstep(0.7, 1.0, r));
	onda *= mascara_ondas * (1.0 - distancia_afuera); // Se apagan al alejarse.

	// 3) Anillo rúnico: segmentos que giran (en sentido contrario en Sobrecarga).
	float banda = 1.0 - smoothstep(0.0, 0.035, abs(r - radio_anillo));
	float giro = t * mix(0.15, -0.6, s);
	float segmentos = step(0.45, fract(angulo / 6.2831853 * cantidad_runas + giro));
	float anillo = banda * segmentos;

	// Halo suave para que el borde del cristal no corte en seco.
	float halo = exp(-max(r - radio_cristal, 0.0) * 9.0) * 0.35;

	vec3 color_base = mix(color_primario.rgb, color_sobrecarga.rgb, s);
	float emision = mix(emision_base, emision_sobrecarga, s) * mix(0.45, 1.0, vida);

	float intensidad = cristal * facetas + onda * mix(0.55, 1.2, s) + anillo * 0.9 + halo;
	vec3 color = color_base * emision * intensidad;
	color = mix(color, vec3(emision * 1.2), corazon * 0.55); // Centro "al blanco".
	color = mix(color, vec3(3.0), destello * cristal);

	float alfa = clamp(intensidad, 0.0, 1.0) * (1.0 - smoothstep(0.94, 1.0, r));
	COLOR = vec4(color, alfa);
}
