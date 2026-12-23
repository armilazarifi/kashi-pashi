shader_type canvas_item;
void fragment(){
	vec2 p = SCREEN_UV;
	float ripple = sin(47.0*p.x + sin(p.y*95.0))*0.026;
	float sheen = exp(-pow(abs((p.y-0.095+ripple*0.1)*85.0),2.0));
	float value = clamp(0.55+(0.11-p.y)*9.0+ripple+0.24*sheen,0.0,1.0);
	float edge = step(0.10,COLOR.r);
	COLOR.rgb = mix(vec3(0.05,0.24,0.24),mix(vec3(0.055,0.25,0.28),vec3(0.10,0.55,0.54),value),edge);
}
