shader_type spatial;
// Der Brandherd bleibt am Munitionsfach. Entfernte Teile behalten Reste
// der Lackierung, die heißesten Bruchkanten kühlen langsam ab.
uniform sampler2D ash : repeat_enable, filter_linear_mipmap;
uniform vec3 paint : source_color;
uniform vec3 seat;
uniform float span;
uniform float heat = 1.0;
uniform float variant;
varying vec3 p;
varying vec3 n;
varying vec3 world;

void vertex() {
	p = VERTEX;
	n = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 weight = pow(abs(n),vec3(4.0));
	weight /= max(0.001,dot(weight,vec3(1.0)));
	vec3 q = p*0.25+variant;
	vec3 deposit = vec3(texture(ash,q.yz).a,texture(ash,q.xz).a,texture(ash,q.xy).a);
	float soot = dot(deposit,weight);
	float flake = texture(ash,(p.xz+p.y*vec2(0.47,-0.79))*2.4+variant).a;
	float hot = 1.0-smoothstep(0.35,2.4,length(world-seat)/span);
	float charred = smoothstep(0.12,0.96,soot*0.41+flake*0.09+hot*0.6+0.12);
	vec3 steel = mix(paint*0.58,vec3(0.073,0.061,0.054),0.19+0.28*flake);
	ALBEDO = mix(steel,vec3(0.012,0.011,0.010),charred)*(0.88+0.24*flake);
	ROUGHNESS = 0.55+0.38*charred;
	METALLIC = 0.49-0.37*charred;
	float edge = smoothstep(0.73,1.04,soot+0.19*flake);
	float burn = hot*hot*heat*heat;
	EMISSION = vec3(1.8,0.19,0.012)*burn*(0.027+edge*edge*(0.29+flake));
}
