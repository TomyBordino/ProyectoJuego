shader_type canvas_item;
// Energía del Núcleo: cristal central que "respira", ondas concéntricas que
// salen hacia afuera y dos anillos rúnicos que giran en sentidos opuestos.
// Se dibuja sobre un ColorRect cuadrado (UV 0..1); fuera del círculo es
// transparente.
//
// `sobrecarga` 0 -> 1 (Pulso de Sobrecarga): mezcla hacia
// `color_sobrecarga`, acelera el flujo y lleva la emisión HDR a 3.5
// (el WorldEnvironment hace brillar todo lo que supera 1.0).
//
// La fase (`fase`) la integra GDScript (EnergiaNucleoVisual): con
// TIME * velocidad, al cambiar la velocidad las ondas pegarían un salto.

uniform vec4 color_primario : source_color = vec4(0.3, 0.8, 1.0, 1.0);
uniform vec4 color_sobrecarga : source_color = vec4(1.0, 0.75, 0.25, 1.0);
uniform float sobrecarga : hint_range(0.0, 1.0) = 0.0;

// Segundos "de flujo" acumulados por script. Sin script: usar_time = true.
uniform float fase = 0.0;
uniform bool usar_time = false;
uniform float velocidad_respaldo = 0.6;

// Radios en UV (0 = centro, 1 = borde del rect).
uniform float radio_cristal : hint_range(0.05, 0.95) = 0.55;
uniform float radio_anillo : hint_range(0.05, 1.0) = 0.8;
uniform float radio_anillo_interior : hint_range(0.05, 1.0) = 0.66;
uniform float cantidad_ondas = 3.0;
uniform float cantidad_runas = 12.0;

// Respiración: latido lento del brillo y del tamaño del cristal.
uniform float velocidad_respiracion = 1.6;
uniform float amplitud_respiracion : hint_range(0.0, 0.5) = 0.12;

// Emisión HDR: normal y con sobrecarga = 1 (> 1.5 para que el Glow florezca).
uniform float emision_base = 1.3;
uniform float emision_sobrecarga = 3.5;
// 1 = vida llena; con poca vida el Núcleo se apaga (hasta 45%).
uniform float vida : hint_range(0.0, 1.0) = 1.0;
// 0 = no dibuja el cristal (lo pone un sprite debajo); quedan ondas y anillos.
uniform float mostrar_cristal : hint_range(0.0, 1.0) = 1.0;
// Destello blanco al recibir daño.
uniform float destello : hint_range(0.0, 1.0) = 0.0;

float anillo_runico(float r, float angulo, float radio, float giro, float densidad) {
	float banda = 1.0 - smoothstep(0.0, 0.03, abs(r - radio));
	float segmentos = step(0.45, fract(angulo / 6.2831853 * densidad + giro));
	return banda * segmentos;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0; // -1..1, centro en 0.
	float r = length(p);
	float angulo = atan(p.y, p.x);
	float s = sobrecarga;
	float t = usar_time ? TIME * velocidad_respaldo : fase;

	// Respiración (con sobrecarga late el doble de rápido).
	float respiracion = sin(t * velocidad_respiracion * mix(1.0, 2.0, s) * 3.0);
	float radio_vivo = radio_cristal * (1.0 + respiracion * amplitud_respiracion * 0.25);

	// 1) Cristal con facetas y centro casi blanco.
	float cristal = 1.0 - smoothstep(radio_vivo * 0.82, radio_vivo, r);
	float facetas = 0.85 + 0.15 * sin(angulo * 6.0 + t * 1.5);
	float corazon = 1.0 - smoothstep(0.0, radio_vivo * 0.6, r);
	cristal *= mostrar_cristal;
	corazon *= mostrar_cristal;

	// 2) Ondas concéntricas que nacen en el cristal y viajan hacia afuera.
	float afuera = (r - radio_cristal) / max(1.0 - radio_cristal, 0.001);
	float onda = 0.5 + 0.5 * sin((afuera * cantidad_ondas - t) * 6.2831853);
	onda = pow(onda, mix(10.0, 4.0, s)); // Más gruesas en sobrecarga.
	onda *= smoothstep(radio_cristal * 0.95, radio_cristal * 1.1, r)
			* (1.0 - smoothstep(0.7, 1.0, r)) * (1.0 - afuera);

	// 3) Anillos rúnicos: el exterior gira lento y el interior al revés.
	//    En sobrecarga ambos aceleran mucho.
	float giro = t * mix(0.15, 0.9, s);
	float anillos = anillo_runico(r, angulo, radio_anillo, giro, cantidad_runas)
			+ anillo_runico(r, angulo, radio_anillo_interior, -giro * 1.6, cantidad_runas * 0.5) * 0.7;

	// Halo suave alrededor del cristal.
	float halo = exp(-max(r - radio_cristal, 0.0) * 9.0) * 0.35 * mostrar_cristal;

	vec3 color_base = mix(color_primario.rgb, color_sobrecarga.rgb, s);
	float emision = mix(emision_base, emision_sobrecarga, s) * mix(0.45, 1.0, vida)
			* (1.0 + respiracion * amplitud_respiracion);

	float intensidad = cristal * facetas + onda * mix(0.55, 1.3, s) + anillos * 0.9 + halo;
	vec3 color = color_base * emision * intensidad;
	color = mix(color, vec3(emision * 1.2), corazon * 0.55); // Centro "al blanco".
	color = mix(color, vec3(3.0), destello * cristal);

	float alfa = clamp(intensidad, 0.0, 1.0) * (1.0 - smoothstep(0.94, 1.0, r));
	COLOR = vec4(color, alfa);
}
