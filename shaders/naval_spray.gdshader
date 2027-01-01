shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
uniform bool curtains;
global uniform float night;
varying float alpha;
varying vec3 tint;
varying float phase;
varying float height_above;

void vertex() {
	float t = INSTANCE_CUSTOM.x;
	float power = INSTANCE_CUSTOM.y;
	float seed = INSTANCE_CUSTOM.z;
	float scale = sqrt(power);
	float x = UV.x*2.0-1.0;
	vec3 velocity;
	float r = fract(COLOR.b+seed);
	float j = fract(COLOR.g+seed*3.71);
	float k = fract(COLOR.a+seed*13.0);
	float angle = (COLOR.r+seed)*TAU;
	phase = angle+seed*7.0;
	if (curtains) {
		// Finne aus der Einschlagkrone. Jede Höhe erhält eine andere
		// Startgeschwindigkeit, die Spitze löst sich in Tropfen auf.
		float tip = 0.88+0.075*cos(x*3.1+phase)+0.085*sin(x*11.4+3.0*phase);
		float u = UV.y;
		float launch = max(0.0,t-0.085*k);
		float rise = (5.2+4.35*r)*tip*scale;
		float reach = (1.1+2.7*(1.0-r))*scale;
		vec2 radial = vec2(cos(angle),sin(angle));
		float height = launch*(rise*(0.15+0.85*u)-4.905*launch);
		height_above = height;
		float width = (0.25+0.67*j)*scale*(1.0+0.34*sin(u*13.0+phase))*(1.0-0.56*u);
		vec2 offset = radial*(0.15*scale+launch*reach*(0.53+0.47*u));
		offset += vec2(-radial.y,radial.x)*x*width;
		offset += vec2(sin(phase+u*13.0),cos(phase*1.6+u*11.0))*launch*0.17;
		VERTEX = vec3(offset.x,height,offset.y);
		POSITION = PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.0);
		alpha = 1.0-smoothstep(0.25,0.84,launch/max(0.01,rise*0.204));
		tint = mix(vec3(0.10,0.28,0.32),vec3(0.87,0.95,1.0),0.18+0.50*u+0.32*j);
	} else {
		bool hit = INSTANCE_CUSTOM.w>0.5;
		if (hit) {
			float speed = scale*(1.35+4.6*j);
			velocity = vec3(sin(angle)*speed,scale*(3.25+7.6*r),cos(angle)*speed);
		} else {
			velocity = vec3(1.0+3.0*j,0.95+3.0*r,1.4-3.1*k)*scale;
		}
		vec3 pos = velocity*t-vec3(0.0,4.905*t*t,0.0);
		height_above = pos.y;
		vec3 center = (MODELVIEW_MATRIX*vec4(pos,1.0)).xyz;
		vec3 v = mat3(MODELVIEW_MATRIX)*(velocity-vec3(0.0,9.81*t,0.0));
		vec2 axis = normalize(v.xy+vec2(0.0001));
		float size = (hit?0.018:0.013)*(0.28+0.83*k)*scale;
		center.xy += size*(x*vec2(-axis.y,axis.x)+(UV.y*2.0-1.0)*axis*(1.0+length(v)*0.28));
		POSITION = PROJECTION_MATRIX*vec4(center,1.0);
		alpha = smoothstep(0.0,0.07,pos.y)*(0.32+0.62*j);
		tint = mix(vec3(0.55,0.78,0.83),vec3(1.27),k);
	}
}

void fragment() {
	vec2 p = UV*2.0-1.0;
	float mask;
	if (curtains) {
		float turbulence = sin(p.x*24.0+phase)*sin(p.y*38.0+phase)+0.53*sin(p.x*73.0+p.y*79.0);
		mask = (1.0-smoothstep(0.42,1.05,abs(p.x)+0.23*turbulence))*(1.0-smoothstep(0.55,1.02,p.y+0.29*turbulence));
		mask *= (0.50+0.25*turbulence)*smoothstep(0.0,0.16,height_above);
	} else {
		mask = 1.0-smoothstep(0.06,1.0,dot(p,p));
	}
	ALBEDO = tint*(1.0-night*0.77);
	ALPHA = alpha*mask;
}
