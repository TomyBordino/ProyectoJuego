shader_type canvas_item;
// Disolución elemental de enemigos + destello de impacto.
//
// - `progreso` 0 -> 1: el cuerpo se deshace siguiendo el ruido; justo en el
//   frente de corte queda un borde brillante en HDR (> 1.0) que el Glow del
//   WorldEnvironment convierte en bloom.
// - Incluye los uniforms de flash.gdshader (`flash`, `flash_color`), así
//   FlashComponent sigue funcionando con el mismo material.
// - Funciona con _draw() (los enemigos actuales no tienen UV): el ruido se
//   muestrea con la posición local del vértice. Para un Sprite2D con textura
//   activar `usar_uv`.

// Asignar un NoiseTexture2D (FastNoiseLite, Seamless = On) en el Inspector.
uniform sampler2D noise_texture : repeat_enable, filter_linear;
uniform float progreso : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_borde : source_color = vec4(1.0, 0.55, 0.15, 1.0);
uniform float grosor_borde : hint_range(0.0, 0.5) = 0.08;
// Multiplicador HDR del borde: > 1 para que supere el umbral del Glow.
uniform float intensidad_borde = 2.5;
// Píxeles que ocupa una repetición del ruido (solo si usar_uv = false).
uniform float escala_ruido = 48.0;
uniform bool usar_uv = false;

// Destello blanco al recibir daño (antes vivía en flash.gdshader).
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

varying vec2 posicion_local;

void vertex() {
	posicion_local = VERTEX; // Coordenadas locales del nodo, en píxeles.
}

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash);

	vec2 coordenada = usar_uv ? UV : posicion_local / escala_ruido;
	float ruido = texture(noise_texture, coordenada).r;

	// El umbral llega a 1 + grosor: con progreso = 1 no queda ni el borde.
	float umbral = progreso * (1.0 + grosor_borde);
	float corte = ruido - umbral; // < 0 = ya disuelto.
	if (progreso > 0.0 && corte < 0.0) {
		discard;
	}

	// 1 justo en el frente de corte, 0 a `grosor_borde` de distancia.
	float borde = 1.0 - smoothstep(0.0, max(grosor_borde, 0.0001), corte);
	// Con progreso = 0 no hay borde (si no, brillarían las zonas de ruido bajo).
	borde *= clamp(progreso * 25.0, 0.0, 1.0);
	COLOR.rgb = mix(COLOR.rgb, color_borde.rgb * intensidad_borde, borde);
}
