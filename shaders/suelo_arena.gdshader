shader_type canvas_item;
// Suelo procedural de la arena (respaldo mientras no exista arena_floor.png):
// losas de obsidiana (Voronoi) con juntas, grano fino, círculos rúnicos
// grabados alrededor del Núcleo y viñeta. Todo con bajo contraste y valores
// < 0.25: nunca supera el umbral del Glow ni compite con los disparos.
// Coordenadas en píxeles locales del ColorRect (no depende de UV ni tamaño).

uniform vec3 color_base : source_color = vec3(0.075, 0.08, 0.11);
uniform vec3 color_junta : source_color = vec3(0.035, 0.037, 0.055);
uniform vec3 color_runa : source_color = vec3(0.25, 0.4, 0.55);
// Centro de los círculos rúnicos (posición del Núcleo, en px locales).
uniform vec2 centro = vec2(640.0, 360.0);
uniform float tamano_losa = 140.0;
uniform float ancho_junta = 0.035;
// Radios de los tres círculos grabados (px).
uniform vec3 radios_runas = vec3(110.0, 300.0, 430.0);
uniform float intensidad_runas : hint_range(0.0, 1.0) = 0.22;
uniform float radio_vineta = 760.0;

varying vec2 posicion;

void vertex() {
	posicion = VERTEX;
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// x = distancia al borde de la celda, y = valor aleatorio de la celda.
vec2 voronoi(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 r = g + hash2(n + g) - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	md = 8.0;
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 r = g + hash2(n + g) - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	return vec2(md, hash1(n + mg));
}

// Línea fina de 1.5 px a distancia `radio` del centro.
float circulo(float d, float radio, float grosor) {
	return 1.0 - smoothstep(0.0, grosor, abs(d - radio));
}

void fragment() {
	vec2 p = posicion;

	// Losas: cada una con un tono apenas distinto, juntas oscuras.
	vec2 v = voronoi(p / tamano_losa);
	vec3 color = color_base * (0.85 + v.y * 0.3);
	color *= 0.93 + 0.07 * hash1(floor(p / 3.0)); // Grano de la piedra.
	color = mix(color, color_junta, 1.0 - smoothstep(0.0, ancho_junta, v.x));

	// Círculos rúnicos grabados alrededor del Núcleo.
	vec2 desde_centro = p - centro;
	float d = length(desde_centro);
	float angulo = atan(desde_centro.y, desde_centro.x);
	float runas = circulo(d, radios_runas.x, 1.5) + circulo(d, radios_runas.x + 8.0, 1.0) * 0.6;
	runas += circulo(d, radios_runas.y, 1.5);
	// Marcas cortas alrededor del círculo medio, como un reloj rúnico.
	float marcas = step(0.86, fract(angulo / 6.2831853 * 36.0));
	runas += marcas * (1.0 - smoothstep(4.0, 10.0, abs(d - radios_runas.y - 12.0))) * 0.7;
	runas += circulo(d, radios_runas.z, 2.0) * 0.8;
	// Radios que unen los círculos (6 ejes).
	float eje = 1.0 - smoothstep(0.0, 0.006, abs(fract(angulo / 6.2831853 * 6.0 + 0.5) - 0.5));
	runas += eje * step(radios_runas.x, d) * step(d, radios_runas.z) * 0.35;
	color += color_runa * runas * intensidad_runas;

	// Viñeta: el centro (donde se pelea) un poco más claro que los bordes.
	color *= mix(0.55, 1.0, 1.0 - smoothstep(radio_vineta * 0.35, radio_vineta, d));
	COLOR = vec4(color, 1.0);
}
