shader_type canvas_item;
// Recolorie une lettre d'Elena (dessinée en vert) avec une couleur de sa palette,
// en gardant le grain du feutre, et ajoute un contour si on le demande.

uniform vec4 couleur : source_color = vec4(0.38, 0.62, 0.15, 1.0);
uniform float reference_luminance = 0.53;   // clarté moyenne du vert d'Elena
uniform float contour = 0.0;                // épaisseur du contour, en pixels de l'image
uniform vec4 couleur_contour : source_color = vec4(0.12, 0.11, 0.13, 1.0);

// La couleur du nœud (modulate) : pour pouvoir faire disparaître le texte en fondu.
varying vec4 teinte;

void vertex() {
	teinte = COLOR;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float lum = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	vec3 c = clamp(couleur.rgb + vec3(lum - reference_luminance) * 0.8, 0.0, 1.0);
	if (contour > 0.0) {
		float m = 0.0;
		for (int i = 0; i < 16; i++) {
			vec2 d = vec2(cos(6.2831853 * float(i) / 16.0), sin(6.2831853 * float(i) / 16.0));
			m = max(m, texture(TEXTURE, UV + d * contour * TEXTURE_PIXEL_SIZE).a);
			m = max(m, texture(TEXTURE, UV + d * contour * 0.5 * TEXTURE_PIXEL_SIZE).a);
		}
		COLOR = vec4(mix(couleur_contour.rgb, c, t.a), max(t.a, m)) * teinte;
	} else {
		COLOR = vec4(c, t.a) * teinte;
	}
}
