shader_type canvas_item;

render_mode unshaded, blend_mix;

// Post-proceso: viñeta, grano (film grain), color grading, bloom sutil.
// Se aplica en un CanvasLayer sobre toda la escena.
// Muestrea SCREEN_TEXTURE via uniform con hint_screen_texture.

uniform float vignette_strength = 0.35;     // 0..1
uniform float vignette_radius = 0.75;       // 0..1 (radio relativo al centro)
uniform float vignette_smoothness = 0.45;   // 0..1 (suavidad del borde)

uniform float grain_strength = 0.03;        // 0..1 (intensidad grano)
uniform float grain_scale = 1.0;            // escala del ruido de grano
uniform float grain_animation_speed = 8.0;  // velocidad animación grano

// Color grading: lift/gamma/gain (sombras/medios/altas luces)
uniform vec3 lift = vec3(0.0, 0.0, 0.0);    // -1..1
uniform vec3 gamma = vec3(1.0, 1.0, 1.0);   // 0.1..3
uniform vec3 gain = vec3(1.0, 1.0, 1.0);    // 0..2

// Saturación global
uniform float saturation = 1.0;             // 0..2

// Contraste
uniform float contrast = 1.0;               // 0..3

// Bloom sutil (threshold + intensity)
uniform float bloom_threshold = 0.85;       // 0..1
uniform float bloom_intensity = 0.15;       // 0..1
uniform float bloom_radius = 0.02;          // radio en UV (0..0.1)

// Screen texture para post-proceso
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

vec3 apply_lift_gamma_gain(vec3 color) {
	// Lift (sombras)
	color = color + lift * (1.0 - color);
	// Gamma (medios)
	color = pow(max(color, vec3(0.0)), vec3(1.0) / max(gamma, vec3(0.01)));
	// Gain (altas luces)
	color = color * gain;
	return color;
}

vec3 apply_saturation(vec3 color, float sat) {
	float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
	return mix(vec3(lum), color, sat);
}

vec3 apply_contrast(vec3 color, float cont) {
	return (color - 0.5) * cont + 0.5;
}

float vignette(vec2 uv) {
	vec2 center = vec2(0.5, 0.5);
	float dist = distance(uv, center) / vignette_radius;
	float vig = smoothstep(1.0 - vignette_smoothness, 1.0 + vignette_smoothness, dist);
	return mix(1.0, 1.0 - vignette_strength, vig);
}

float grain(vec2 uv, float time) {
	// Ruido animado simple usando hash
	vec2 p = uv * grain_scale + time * grain_animation_speed * 0.01;
	vec2 i = floor(p);
	vec2 f = fract(p);
	// Hash simple
	float n = sin(dot(i, vec2(127.1, 311.7))) * 43758.5453;
	n = fract(n) * 2.0 - 1.0;
	return n;
}

vec3 bloom_sample(sampler2D tex, vec2 uv, float radius) {
	vec3 bloom = vec3(0.0);
	float weight_sum = 0.0;
	// Muestreo gaussiano simple (5x5)
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			vec2 offset = vec2(float(x), float(y)) * radius;
			vec3 sample = texture(tex, uv + offset).rgb;
			float w = exp(-(float(x*x + y*y)) / (2.0 * radius * radius * 4.0));
			bloom += sample * w;
			weight_sum += w;
		}
	}
	return bloom / weight_sum;
}

void fragment() {
	// Usar screen_texture uniform con hint_screen_texture
	vec3 color = texture(screen_texture, SCREEN_UV).rgb;
	float alpha = texture(screen_texture, SCREEN_UV).a;

	// Bloom: extraer altas luces y difuminar
	if (bloom_intensity > 0.0) {
		vec3 bright = max(color - bloom_threshold, vec3(0.0));
		vec3 bloom = bloom_sample(screen_texture, SCREEN_UV, bloom_radius);
		color += bloom * bloom_intensity * step(bloom_threshold, max(max(color.r, color.g), color.b));
	}

	// Color grading
	color = apply_lift_gamma_gain(color);
	color = apply_saturation(color, saturation);
	color = apply_contrast(color, contrast);

	// Viñeta
	color *= vignette(SCREEN_UV);

	// Grano (film grain)
	if (grain_strength > 0.0) {
		float g = grain(SCREEN_UV, TIME);
		color += g * grain_strength;
	}

	// Clamp final
	color = clamp(color, 0.0, 1.0);

	COLOR = vec4(color, alpha);
}