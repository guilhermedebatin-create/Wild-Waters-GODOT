shader_type spatial;
render_mode cull_disabled, specular_disabled;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.xz += UV.y*vec2(.095,.043)*(sin(p.z*.74+TIME*1.5)+.32*sin(p.x*2.+TIME*3.));
}
void fragment(){
	float vein = 1. - smoothstep(.0,.065,abs(UV.x-.5));
	float grain = sin(UV.y*71.+abs(UV.x-.5)*12.);
	ALBEDO=COLOR.rgb*(.92+.30*UV.y+.17*vein+.046*grain);
	ROUGHNESS=1.;
	NORMAL=FRONT_FACING?NORMAL:-NORMAL;
}
