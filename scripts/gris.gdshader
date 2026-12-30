shader_type canvas_item;
// Un arbre abîmé par Meurtue : le dessin d'Elena en gris (il retrouve ses couleurs avec sylvo).

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(g * 0.85), c.a);
}
