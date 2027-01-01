// Gemeinsame Bewegung von Stamm und Laub, damit kein Blatt vom Zweig rutscht.
// Verschiebung in Modellkoordinaten; hoch oben stark, am Boden null.
vec3 tree_sway(vec3 v, mat4 model, float time, float wind, float height) {
	vec3 origin = model[3].xyz;
	float h = clamp(v.y / height, 0.0, 1.3)*smoothstep(0.50,0.80,normalize(model[1].xyz).y);
	float phase = time * 1.6 + origin.x * 0.13 + origin.z * 0.11;
	float gust = 0.6 + 0.4 * sin(time * 0.35 + origin.x * 0.02);
	float wave = smoothstep(0.55, 1.0, sin(dot(origin.xz, vec2(0.21, 0.09)) - time * 2.1));
	vec2 force = (vec2(sin(phase), cos(phase * 0.8 + 1.3) * 0.6) * gust + vec2(0.82, 0.31) * wave) * wind * h * h;
	return vec3(force.x, 0.0, force.y) * mat3(model) / max(0.01, dot(model[0].xyz, model[0].xyz));
}
