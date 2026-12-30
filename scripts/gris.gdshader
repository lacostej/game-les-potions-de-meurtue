shader_type canvas_item;
// La nature abîmée : le dessin d'Elena recolorié (il retrouve ses couleurs avec sylvo ou florie).
//  mode 0 : gris (Meurtue) ; 1 : sucre d'orge (Mailliau, arbres) ; 2 : barbe à papa (Mailliau, buissons).
uniform int mode = 0;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 r = vec3(g * 0.85);
	if (mode == 1) {
		// rouge et blanc : les parties claires deviennent blanches, les foncées rouges
		r = mix(vec3(0.85, 0.12, 0.2), vec3(1.0, 0.96, 0.96), smoothstep(0.35, 0.75, g));
		r *= mix(0.55, 1.0, smoothstep(0.05, 0.25, g));   // garder les traits noirs
	} else if (mode == 2) {
		// rose clair et doux : même les parties foncées du buisson deviennent roses
		r = mix(vec3(0.97, 0.62, 0.82), vec3(1.0, 0.9, 0.97), smoothstep(0.0, 0.5, g));
		r *= mix(0.55, 1.0, smoothstep(0.03, 0.1, g));   // seulement les vrais traits noirs restent foncés
	}
	COLOR = vec4(r, c.a);
}
