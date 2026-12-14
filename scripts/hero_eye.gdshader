shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 iris : source_color;
uniform vec2 gaze;
uniform float spacing;
uniform float tilt;
uniform float opening;
uniform float closure;
varying vec3 point;

void vertex(){
    point = VERTEX;
}

void fragment(){
    // Lidschnitt in Millimetern, identisch zur geöffneten Kontur im Modell.
    float side = sign(point.x);
    float t = (abs(point.x)*1000.0-spacing)/16.0;
    float arch = pow(max(0.0,1.0-t*t),0.8);
    float h = point.y*1000.0-1697.0-tilt*t;
    float mid = 1.2*arch*(0.6-t);
    float low = mix(mid-5.0*arch*opening,-2.0*arch,closure);
    float high = mix(mid+6.0*arch*opening,-2.0*arch,closure);
    if (h<low || h>high || closure>0.985) discard;
    vec3 center = vec3(side*(spacing-4.0),1698.0,91.5);
    vec3 n = normalize(point*1000.0-center);
    // Die optische Achse bleibt unabhängig vom Lidschluss.
    vec3 axis = normalize(vec3(side*0.16+gaze.x,0.035+gaze.y,1.0));
    vec3 east = normalize(cross(vec3(0.0,1.0,0.0),axis));
    vec2 uv = vec2(dot(n,east),dot(n,cross(axis,east)))*2.8;
    float r = length(uv);
    float a = atan(uv.y,uv.x);
    float fibers = 0.19*sin(53.0*a+r*6.0)+0.09*sin(97.0*a-r*12.0);
    vec3 pigment = iris*(0.91+fibers+0.28*cos(r*12.0));
    pigment *= 1.0-0.72*smoothstep(0.78,0.97,r);
    pigment = mix(vec3(0.004,0.003,0.002),pigment,smoothstep(0.44,0.52,r));
    vec3 sclera = mix(vec3(0.40,0.375,0.36),vec3(0.27,0.16,0.14),smoothstep(0.35,0.89,abs(t)));
    float shade = 0.42+0.58*smoothstep(0.0,4.5,high-h);
    ALBEDO = mix(pigment,sclera,smoothstep(0.94,1.04,r))*shade;
    ROUGHNESS = mix(0.135,0.29,smoothstep(0.8,1.1,r));
    SPECULAR = 0.53;
    // Weiches Fensterlicht auf der gekrümmten Hornhaut, im Blickraum gespiegelt.
    vec3 reflected = reflect(-VIEW,NORMAL);
    float shine = smoothstep(0.984,0.999,dot(reflected,normalize(vec3(-0.4,0.39,1.0))));
    vec2 glint = uv-vec2(-0.24,0.28)+gaze*1.4;
    float sky = (1.0-smoothstep(0.045,0.19,length(glint)))*0.88;
    EMISSION = vec3(0.86,0.92,1.0)*(shine+sky)*shade;
}
