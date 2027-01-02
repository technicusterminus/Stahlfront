#include "res://shaders/gust.gdshaderinc"
global uniform float wetness;
// Gemeinsame Bewegung von Stamm und Laub, damit kein Blatt vom Zweig rutscht.
// Verschiebung in Modellkoordinaten; hoch oben stark, am Boden null.
vec3 tree_sway(vec3 v, mat4 model, float time, float wind, float height) {
	vec3 origin = model[3].xyz;
	float h = clamp(v.y / height, 0.0, 1.3)*smoothstep(0.50,0.80,normalize(model[1].xyz).y);
	float lag = 0.11+0.19*min(1.5,length(model[1].xyz));
	vec2 force = gust_at(origin.xz,time-lag,wetness)*wind*h*h;
	return vec3(force.x, 0.0, force.y) * mat3(model) / max(0.01, dot(model[0].xyz, model[0].xyz));
}
