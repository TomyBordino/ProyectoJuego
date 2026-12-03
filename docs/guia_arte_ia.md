# Core Defense — Guía de producción visual con IA

Estética objetivo: **"Arcane Minimalist / Vector Dark"**. El fondo es piedra oscura o vacío cósmico, con runas neón y alto contraste.
Regla de oro: **el fondo nunca brilla; solo brilla lo que importa** (proyectiles, núcleos de enemigos, el Núcleo).
El brillo real lo pone Godot (HDR + Glow), no la imagen.

---

## 0. Paleta cromática fija

| Uso | Hex | Notas |
|---|---|---|
| Vacío / fondo | `#07080D` | Casi negro azulado |
| Piedra base | `#14161F` | Suelo, altar |
| Piedra luz | `#232736` | Grabados del suelo (bajo contraste) |
| Constructo enemigo | `#1A1C24` → `#2E3240` | Grafito, mate |
| Núcleo (primario) | `#4CD3FF` | Cian arcano |
| Sobrecarga | `#FFBF40` | Oro |
| Fuego | `#FF7F1A` | = `RunaData.color_de_elemento(FUEGO)` |
| Hielo | `#80BFFF` | |
| Rayo | `#FFF259` | |
| Arcano | `#B35AFF` | |

Los enemigos se generan con sus zonas brillantes en **blanco / gris neutro**. Godot los tiñe después con `modulate` o con el shader.

---

## 1. Style Anchor (pegar al FINAL de cada prompt)

```
dark arcane minimalist vector style, clean geometric shapes, crisp hard edges,
flat matte dark surfaces with subtle bevels, thin glowing rune lines,
strong silhouette, high contrast, limited palette, deep blue-black and graphite tones,
orthographic top-down view, centered composition, no perspective distortion,
soft rim light from above, game asset, 2D sprite, clean readable at small size
```

**Negative prompt** (Leonardo / Scenario; en Midjourney va con `--no`):

```
text, letters, watermark, signature, logo, frame, border, photo, realistic skin,
noise, grain, blurry, painterly brush strokes, isometric, 3/4 view, perspective,
drop shadow on background, busy background, gradient background, multiple objects,
cropped, cut off, lens flare, bloom
```

> **Por qué "no bloom":** si la IA pinta el halo, Godot le suma otro y todo queda borroso. Pedí bordes nítidos; el Glow lo agrega el `WorldEnvironment`.

**Consistencia:**
- **Midjourney:** fijá `--sref <url de tu mejor imagen>` y `--seed` en toda la serie. Usá `--style raw` para que no "embellezca".
- **Leonardo:** usá el mismo *Element / Style Reference* y el mismo modelo (p. ej. *Phoenix* o *Kino*). Activá **Transparency** en los sprites.
- **Scenario:** generá 15–25 imágenes buenas con este anchor y **entrená un modelo propio** con ellas. A partir de ahí la consistencia es mucho mayor que con prompts sueltos.

---

## 2. Prompts por asset

### 2.1 El Núcleo Mágico
- **Resolución:** 1024×1024 → se exporta a **256×256** (el Núcleo mide 64 px; ×4 para nitidez y zoom).
- **Formato:** PNG con transparencia.

```
top-down view of a floating magic crystal core hovering above a circular runic altar,
the crystal is a faceted octahedron seen from directly above, pale white-cyan inner light,
the altar is dark obsidian stone with a ring of engraved geometric runes,
runes are thin white lines, transparent background, isolated object,
[STYLE ANCHOR]
```
- **Midjourney:** `--ar 1:1 --style raw --no background, text, shadow`
- **Tip:** generá **dos capas por separado**, altar solo y cristal solo. El cristal va encima, con el shader `energia_nucleo` o con `modulate` HDR. El altar queda mate, como base.

### 2.2 Enemigos (constructos geométricos)
- **Resolución:** 1024×1024 → exportar a **128×128** (Enjambre: 64×64; Coloso: 256×256).
- **Formato:** PNG con transparencia.
- **Clave:** cuerpo oscuro mate + "núcleo" o líneas en **blanco puro neutro** (sin color), para teñirlos en Godot.

Prefijo común:
```
top-down view of a dark geometric arcane construct enemy, graphite matte armor plates,
glowing core and energy lines in pure neutral white (no color), transparent background,
isolated single creature,
```

| Arquetipo | Agregar al prefijo |
|---|---|
| **Enjambre** | `tiny fast drone, small triangular shard body with three sharp points, single white glowing eye in the center, minimal detail` |
| **Coloso** | `massive heavy golem construct, thick hexagonal armored shell, layered stone plates, large pulsing white core visible through cracks, slow and heavy silhouette` |
| **Tirador** | `ranged turret construct, diamond-shaped body with a long forward-pointing emitter prong, white glowing lens at the tip, two small stabilizer fins` |
| **Escudado** | `guardian construct holding a curved frontal energy shield, crescent-shaped white glowing barrier on one side, compact square body behind it` |

Cerrá siempre con `[STYLE ANCHOR]`.
- **Midjourney:** `--ar 1:1 --style raw --no color, background, text`
- **Orientación:** pedí que "miren" hacia **la derecha** (`facing right`). En Godot, la rotación 0 apunta a +X.

### 2.3 Íconos de Runas y Reliquias
- **Resolución:** **512×512** → exportar a 128×128 (y 64×64 para el anillo).
- **Formato:** PNG con transparencia.

```
square game icon card, 512x512, a single centered arcane rune symbol,
bold simple glyph readable at 32 pixels, thick strokes,
surrounded by a thin engraved square runic border with small corner ornaments,
dark obsidian card background, glyph in bright white, transparent outside the card,
[STYLE ANCHOR]
```

Reemplazá *a single centered arcane rune symbol* por el motivo:

| Runa / Reliquia | Motivo |
|---|---|
| Chispa Ígnea | `a stylized flame spark glyph` |
| Fragmento Glacial | `a sharp ice crystal shard glyph` |
| Arco Voltaico | `a zigzag lightning arc glyph` |
| Pulso Arcano | `concentric circles radiating from a dot` |
| Orbe Gravitatorio | `a sphere with orbiting ring` |
| Lanza Prismática | `a long piercing spear made of a prism` |
| Modificadores | `a geometric gear-like sigil` + su idea (split, bounce, echo…) |
| Reliquias | `an ancient artifact object (chalice / ember / eye), more ornate border, gold engraved lines` |

- **Glifo en blanco:** se tiñe en Godot con el color del elemento (`modulate`). Así un mismo PNG sirve para todas las versiones.
- **Prueba de legibilidad:** achicá el ícono a 32×32. Si no se reconoce, simplificá el prompt (`bolder, fewer details`).

### 2.4 Suelo de la Arena
- **Resolución:** **1024×1024**, seamless/tileable.
- **Formato:** PNG o JPG (sin transparencia).

```
seamless tileable texture, top-down flat view of dark obsidian stone floor,
subtle engraved geometric rune patterns and faint circular sigils,
very low saturation, very low contrast, dark blue-gray tones,
no bright spots, no glow, no highlights, matte surface, even lighting,
background texture that does not draw attention,
[STYLE ANCHOR]
```
- **Midjourney:** `--tile --ar 1:1 --style raw --no glow, light, color`
- **Leonardo:** activá **Tiling**.
- **Objetivo de valores:** píxel más claro ≤ `#2A2E3C`. Si queda más claro, bajá niveles (ver §3).

---

## 3. Limpieza post-generación (antes de importar)

1. **Elegir y recortar**
   - Descartá los que tengan perspectiva o sombras proyectadas.
   - Recortá al contenido y dejá el objeto centrado con un margen de ~6% (el Glow necesita aire alrededor).
2. **Quitar fondo** (si la herramienta no dio transparencia): Photopea / remove.bg / `rembg`.
   - Revisá los bordes: borrá halos claros con *Defringe* de 1–2 px.
   - Bordes sucios + Glow = contorno gris feo.
3. **Neutralizar color en enemigos e íconos**
   - Desaturá a 0% las zonas brillantes. Así `modulate` las tiñe con precisión.
   - Ajustá Niveles para que el núcleo sea blanco puro `#FFFFFF` y la armadura no pase de `#3A3E4A`.
4. **Suelo**
   - Revisá que repita bien: *Offset* 50% en Photopea; corregí las costuras con el pincel corrector.
   - Bajá contraste y saturación hasta que los proyectiles se lean encima.
5. **Escalar al tamaño final** (×2 o ×4 del tamaño en pantalla) con un filtro de calidad (Lanczos).
   - No importes 1024 px para algo que se ve a 32 px.
6. **Exportar** como PNG-24 con alfa. El suelo puede ir como JPG de calidad 90.
7. **Importar en Godot 4** (pestaña *Import*; después *Reimport*):

| Asset | Compress → Mode | Mipmaps | Otros |
|---|---|---|---|
| Sprites (Núcleo, enemigos) | **Lossless** | Off | `Fix Alpha Border` On |
| Íconos UI | **Lossless** | Off | — |
| Suelo 1024 tileable | **VRAM Compressed** | Off (en 2D sin zoom) | En el Sprite2D/TextureRect: `texture_repeat = Enabled` |

   - **VRAM Compressed** (BPTC/ASTC/ETC2) ahorra mucha memoria. Úsalo en texturas grandes y opacas como el suelo.
   - En sprites con bordes neón o degradados finos genera "bloques"; para esos va **Lossless**.
   - Si en el futuro hay muchas texturas, guardá un preset con *Preset → Set as Default* por carpeta (`assets/sprites/…`, `assets/ui/…`).
8. **Conectar al shader**
   - Para usar un sprite en un enemigo, agregá un `Sprite2D` hijo con `use_parent_material = true`. Así hereda el material de disolución y el flash.
   - El shader muestrea el ruido en píxeles locales (`usar_uv = false`), así que no hace falta tocar nada.
