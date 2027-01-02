// Wind folgt der Neigung der Regenfäden (+X, +Z). Die breite Front
// und ihre kurzen Wirbel benutzen dieselben Weltkoordinaten am Ufer.
vec2 gust_at(vec2 p,float t,float rain) {
	float along = dot(p,vec2(0.923,0.385));
	float crosswind = dot(p,vec2(-0.385,0.923));
	float bend = sin(crosswind*0.19-t*0.62);
	float front = sin(along*0.24-t*2.15+0.74*bend);
	float eddy = sin(along*0.57+crosswind*0.28-t*3.4);
	float pressure = 0.19+smoothstep(-0.54,1.0,front)*0.82+0.16*eddy;
	return vec2(0.923-0.09*bend,0.385+0.21*bend)*pressure*(1.0+1.12*rain);
}
