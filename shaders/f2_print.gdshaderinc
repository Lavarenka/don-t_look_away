// Старый отпечаток на хлоросеребряной бумаге. Координаты дефектов
// привязаны к листу, при подмене кадра они остаются на своих местах.
uniform sampler2D exposure : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float serial = 0.0;

float speck(vec2 p) {
	vec3 a = fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

vec3 develop(vec2 p) {
	vec2 q = (p-vec2(.031,.043))/vec2(.938,.848);
	vec2 uv = (q-.5)*vec2(.842,1.)+.5;
	// На втором снимке оставляем лицо манекена у правого края целиком.
	if (serial == 1.0) uv.x += .063;
	vec3 src = texture(exposure,uv).rgb;
#ifdef PRINT_SRGB
	if (!linear_canvas) src=pow(max(src,vec3(0.)),vec3(2.2));
#endif
	vec2 xy = (p+serial)*vec2(1200.,889.);
	float grain = speck(floor(xy));
	float pulp = speck(floor(xy*.42));
	float d = distance(q,vec2(.51,.47));
	float luma = dot(src,vec3(.28,.61,.11));
	vec3 silver = mix(vec3(luma),src,.31);
	silver = pow(max(silver,vec3(.0)),vec3(.845))*1.13;
	silver *= mix(vec3(.83,.94,1.05),vec3(1.08,.965,.78),smoothstep(.015,.45,luma));
	silver *= 1.-.54*smoothstep(.27,.74,d);
	silver = .012+silver*(.87+.23*grain);
	float scratch = step(.997,speck(vec2(floor(xy.x*.65+.004*xy.y),serial)));
	silver += (.07*scratch+.16*step(.9988,grain)) * pulp;
	vec2 b = min(p,1.-p);
	float edge = min(1.35*b.x,b.y);
	vec3 paper=vec3(.81,.708,.522)*(.89+.1*grain+.06*pulp);
	paper *= .70+.30*smoothstep(0.,.021,edge);
	float inner = min(min(q.x,1.-q.x),min(q.y,1.-q.y));
	vec3 ink = mix(paper,silver,smoothstep(-.001,.001,inner));
	float crease = abs(p.y-1.45*p.x-.82+.039*serial);
	return ink * (1.-.29*exp(-crease*215.)) + .036*exp(-abs(crease-.005)*310.);
}
