shader_type canvas_item;
// Mezcla el color dibujado hacia `flash_color` según `flash` (0 = normal, 1 = blanco).
// Funciona con _draw(), sprites y polígonos: no depende de texturas.

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash);
}
