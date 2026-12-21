shader_type spatial;
// Lack und trockene Erde im Bauteilraum. Die Projektion bleibt an der
// beweglichen Baugruppe, auch wenn der Turm gegen die Wanne dreht.
uniform sampler2D dirt_map : repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_data : repeat_enable, filter_linear_mipmap;
uniform sampler2D paint : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 soil : source_color;
uniform bool baked = false;
uniform bool colors = false;
uniform float age = 0.6;
uniform bool skirt = false;
uniform bool upper = false;
uniform bool hardware = false;
uniform bool engine = false;
uniform bool tread = false;
uniform bool wheel = false;
uniform bool markings = false;
instance uniform float battle_scars = 0.0;
// x Staub, y anhaftende Erde, z Wasserfilm, w Schnee.
instance uniform vec4 field_coat = vec4(0.0);
// Lüfterwinkel, Wärme, Motorvibration, Last. Alle Werte folgen der Spielzeit.
instance uniform vec4 mechanism = vec4(0.0);
varying vec3 p;
varying vec3 axis;

mat2 turn(float a) {
	float s = sin(a), c = cos(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	p = VERTEX;
	axis = NORMAL;
	if (engine) {
		if (UV2.y < -0.5) {
			// Gegenläufige Rotoren unter den feststehenden Schutzgittern.
			mat2 r = turn(sign(UV2.x)*mechanism.x);
			VERTEX.xz = UV2 + r*(VERTEX.xz-UV2);
			NORMAL.xz = r*NORMAL.xz;
		} else if (UV2.x < -2.5) {
			vec2 center = vec2(0.0,UV2.y);
			mat2 r = turn(mechanism.x*2.0);
			VERTEX.xy = center + r*(VERTEX.xy-center);
			NORMAL.xy = r*NORMAL.xy;
			VERTEX.y += mechanism.z;
		} else if (UV2.y > 0.5) {
			vec2 center = vec2(abs(UV2.x),-UV2.y);
			float flap = UV2.x>0.0 ? 0.66*mechanism.y-0.25 : -0.58*mechanism.w;
			mat2 r = turn(flap);
			VERTEX.yz = center + r*(VERTEX.yz-center);
			NORMAL.yz = r*NORMAL.yz;
		} else if (UV2.x>2.5) {
			VERTEX.y += mechanism.z;
			VERTEX.x += mechanism.z*(VERTEX.y-1.42)*1.5;
		}
	}
	if (colors) {
		COLOR.rgb = mix(pow((COLOR.rgb+0.055)/1.055,vec3(2.4)),COLOR.rgb/12.92,lessThan(COLOR.rgb,vec3(0.04045)));
	}
	if (skirt && battle_scars>0.0) {
		float buckle = (1.0-smoothstep(0.0,0.64,abs(p.z-0.60)))*(1.0-smoothstep(-0.2,0.23,p.y));
		VERTEX.y += buckle*battle_scars*0.14;
		VERTEX.x += sign(p.x)*buckle*battle_scars*0.09;
	}
}

void fragment() {
	vec3 n = abs(axis);
	vec2 uv = n.y>max(n.x,n.z) ? p.xz : vec2(n.x>n.z ? p.z : p.x,p.y);
	float near = 1.0 - smoothstep(0.009,0.058,length(fwidth(uv)));
	float coarse = texture(dirt_map,uv*0.185+0.47).r;
	float spots = texture(dirt_map,uv*0.93).r;
	float drip = texture(dirt_map,uv*vec2(1.92,0.146)+0.23).r;
	vec3 micro = texture(metal_data,uv*1.52).rgb-0.5;
	vec3 coat = tint;
	if (colors) { coat *= COLOR.rgb; }
	if (baked) {
		coat *= texture(paint,UV).rgb;
		NORMAL_MAP = texture(relief,UV).rgb;
		NORMAL_MAP_DEPTH = 0.82;
	}
	float height = skirt ? (p.y+0.21)*2.1 : p.y;
	float low = upper ? 0.1 : 1.0-smoothstep(0.12,1.52,height);
	if (wheel || tread) { low = 0.74; }
	float stain = clamp(0.65*coarse+0.53*drip+micro.g,0.0,1.0);
	float stain_edge = 0.36*spots+0.55*stain+0.26*micro.r;
	float mud = smoothstep(0.56,0.81,stain_edge+low*0.12)*age*(0.15+0.62*low);
	float dust = (0.064+0.11*low+0.065*max(0.0,axis.y))*stain;
	float chip = smoothstep(0.79,0.93,spots+0.22*(drip-0.45)+micro.r*0.86);
	float abrasion = near*chip*age;
	float rain = smoothstep(0.6,0.73,drip+0.125*(coarse-0.5));
	coat *= clamp(0.70+0.31*coarse+near*(micro.r*1.5+spots*0.32-0.16)-0.16*rain,0.38,1.35);
	coat = mix(coat,vec3(0.19,0.18,0.16),abrasion*0.75);
	vec3 dirt = soil*clamp(0.48+0.85*spots+1.6*micro.g,0.27,1.7);
	coat = mix(coat,dirt*1.42,dust*(markings ? 0.45 : 1.0));
	coat = mix(coat,dirt,mud*(markings ? 0.38 : 0.78));
	// Staub bleibt auf waagerechten Platten liegen. Spritzer treffen vor allem
	// Laufwerk und Schürzen. Beim Trocknen wird anhaftende Erde heller und matt.
	float film = 0.0;
	float crust = 0.0;
	float powder = 0.0;
	if (dot(field_coat,vec4(1.0))>0.001 && !(hardware && (UV.x>=1.0 || COLOR.b>0.83))) {
		float contact = wheel || tread ? 0.96 : (skirt ? 1.0-smoothstep(-0.2,0.36,p.y) : low);
		float upward = max(0.0,axis.y);
		float exposure = markings ? 0.44 : 1.0;
		float fleck = texture(dirt_map,uv*3.4+vec2(0.35,0.71)).r;
		float pattern = 0.42*spots+0.29*coarse+0.26*fleck+0.11*drip+0.48*micro.g;
		float spray = smoothstep(0.63,0.745,pattern+0.18*contact+0.068*field_coat.y);
		float cover = clamp(0.16+0.64*contact+0.20*upward,0.0,1.0)*exposure;
		film = field_coat.z*clamp(0.39+0.42*upward+0.26*contact+0.36*drip,0.0,1.0);
		float settled = 0.073+0.33*upward+0.31*contact;
		powder = field_coat.x*exposure*clamp(settled*(0.12+pattern)+0.085*spray*contact,0.0,0.52);
		vec3 ochre = vec3(0.31,0.235,0.151)*clamp(0.35+0.79*spots+micro.r*1.15,0.25,1.26);
		coat = mix(coat,ochre,powder*(1.0-film*0.68));
		crust = field_coat.y*cover*(0.24+0.76*spray);
		vec3 earth = mix(vec3(0.257,0.148,0.076),vec3(0.094,0.045,0.023),film);
		coat = mix(coat,earth*clamp(0.26+spots*0.81+fleck*0.54+micro.r*1.3,0.23,1.52),crust);
		coat *= 1.0-0.235*film;
		float frost = field_coat.w*cover*(0.19+spray*0.79);
		coat = mix(coat,vec3(0.63,0.696,0.72)*(0.54+fleck*0.59),frost);
		crust = max(crust,frost);
	}
	float heat = 0.0;
	if (skirt && battle_scars>0.0) {
		float d = length((p.zy-vec2(0.60,-0.10))*vec2(1.0,1.52));
		heat = battle_scars*(1.0-smoothstep(0.08,0.59,d+0.33*(spots-0.52)));
		coat = mix(coat,vec3(0.025,0.017,0.014)+0.035*micro.r,heat*0.94);
	}
	float polish = tread ? smoothstep(0.022,0.046,p.y)*near : 0.0;
	ALBEDO = mix(coat,vec3(0.23,0.21,0.17),polish*0.72);
	METALLIC = clamp((tread ? 0.58 : 0.18)+0.43*abrasion+0.30*polish-mud*0.46,0.0,0.88);
	ROUGHNESS = clamp(0.61+micro.b*0.33+mud*0.28-0.25*abrasion-0.29*polish+heat*0.19,0.32,0.97);
	if (hardware) {
		bool lens = UV.x>=1.0;
		bool laser = COLOR.b>0.83 && COLOR.g>0.62;
		METALLIC = lens ? 0.30 : clamp(METALLIC+0.21,0.0,0.89);
		ROUGHNESS = lens ? 0.16 : max(0.32,ROUGHNESS-0.12);
		if (lens) { ALBEDO = mix(vec3(0.008,0.03,0.042),vec3(0.075,0.29,0.35),UV.y); }
		if (laser) { EMISSION = COLOR.rgb*1.72; }
	}
	METALLIC *= 1.0-0.85*max(powder,crust);
	ROUGHNESS = clamp(ROUGHNESS+0.21*max(powder,crust)-film*(0.38+0.05*drip),0.15,0.97);
	// Ein Relief aus kleinen Lackausbrüchen und den Rändern der Schmutzkruste.
	float bump = near*(0.0025*mud+0.0012*micro.r-0.0010*abrasion+0.007*crust);
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 u = cross(dy,NORMAL), v = cross(NORMAL,dx);
	float det = dot(dx,u);
	NORMAL = normalize(NORMAL-sign(det)*(dFdx(bump)*u+dFdy(bump)*v)/max(0.000001,abs(det)));
}
