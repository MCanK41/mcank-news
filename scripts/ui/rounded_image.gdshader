shader_type canvas_item;
// Yuvarlak köşe ve isteğe bağlı alt koyulaşma.

uniform vec2 size = vec2(100.0);
uniform float radius = 12.0;
uniform float shade = 0.0;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 corner = abs(local - size * 0.5) - size * 0.5 + radius;
	float edge = length(max(corner, 0.0)) - radius;
	COLOR.a *= 1.0 - smoothstep(-0.5, 0.5, edge);
	float dark = smoothstep(0.25, 1.0, local.y / max(size.y, 1.0));
	COLOR.rgb *= 1.0 - shade * dark;
}
