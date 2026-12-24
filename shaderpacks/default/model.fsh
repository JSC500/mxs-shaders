#version 150

in vec3 interp_normal, interp_tangent, interp_viewer;
in vec2 interp_texcoord;

uniform sampler2D u_tex, u_nmap, u_smap;
uniform vec3 u_fog_color;
uniform float u_fog_density;
uniform vec3 u_light_position;
uniform vec4 u_ambient;
uniform vec3 u_diffuse;
uniform float u_shininess;
uniform vec3 u_specular_color;
uniform vec3 u_view_up;
uniform int u_nbones;	/* shared with the game's vertex shader, nonzero on skinned models */

out vec4 f_fragcolor;

#include "common.glsl"

/*
 The shadow map is a frame old and a moving bike has already left it, so a
 skinned model can't shadow itself accurately. It ignores anything this close
 along the sun's direction, about a bike's length, but still darkens under trees
 and other riders.
*/
const float SKINNED_SELF_SHADOW_IGNORE = 2.2;

const float SUN_WRAP = 0.15;
const vec3 GROUND_BOUNCE = vec3(0.38, 0.32, 0.26);
const float SKY_SHEEN = 0.25;
const float SHADED_RIDER_AMBIENT = 0.8;
const float SOLID_ALPHA = 0.97;
const float CUTOUT_EDGE_MAX = 0.03;	/* the most alpha the soft edge spans around the game's 0.75 cut */
const float CUTOUT_ALPHA_CHANGE = 0.004;	/* per pixel, more than glass or water's flat alpha */
const float MIP_ALPHA_GAIN = 0.25;	/* per mip level, keeps distant cut-outs as full as near ones */

/* The mip level the texture is read from, before anisotropic filtering. */
float mip_level(sampler2D tex, vec2 uv)
{
	vec2 size = vec2(textureSize(tex, 0));
	vec2 dx = dFdx(uv * size), dy = dFdy(uv * size);

	return 0.5 * log2(max(max(dot(dx, dx), dot(dy, dy)), 1e-8));
}

void main()
{
	vec4 tex, s;
	vec3 n, t, up, light, albedo, lit, sky, ambient;
	float ndl, sun, power, alpha, hemi, shade, edge, change, coverage, gain, cut;
	bool cutout;
	mat3 m;

	tex = texture(u_tex, interp_texcoord);
	alpha = u_ambient.a * tex.a;
	/*
	 The shadow map only needs the game's cut, first and on its own: at a low sun the sharp map
	 sees tree crowns side on, many deep, and everything below was work for every one of them.
	 Water and glass don't cast, or they shadow themselves and flicker, and anything under
	 SOLID_ALPHA is also under the game's 0.75 or is one of those.
	*/
	if (u_shadow_pass != 0) {
		if (alpha < SOLID_ALPHA)
			discard;
		f_fragcolor = vec4(0.0);
		return;
	}
	change = fwidth(alpha);
	cutout = change > CUTOUT_ALPHA_CHANGE;
	/*
	 Smaller mips average leaves with the gaps around them, so distant crowns fall
	 under the cut in pinholes that flicker as the camera moves. Raising alpha by
	 mip level keeps them full. The shadow map keeps the game's own cut.
	*/
	gain = 1.0 + max(mip_level(u_tex, interp_texcoord), 0.0) * MIP_ALPHA_GAIN;
	if (!cutout)
		gain = 1.0;
	cut = alpha * gain;
	/*
	 Around the cut-out edge the alpha becomes coverage, which MSAA turns into a
	 smooth line. On distant foliage alpha jumps between neighbouring pixels, and
	 an edge that wide would thin whole tree crowns until the sky shows through.
	*/
	edge = clamp((cut - 0.75) / clamp(change * gain, 0.0001, CUTOUT_EDGE_MAX) + 0.5, 0.0, 1.0);
	if (edge <= 0.0)
		discard;
	/*
	 The output alpha is both coverage and blend. The game draws a cut-out's leaf
	 solid from 0.75 up, so only its edge thins it. Glass and water keep theirs.
	*/
	coverage = cutout ? edge : min(alpha, edge);

	light = normalize(u_light_position);

	n = normalize(interp_normal);
	t = normalize(interp_tangent - n * dot(n, interp_tangent));
	m = mat3(t, cross(n, t), n);
	n = normalize(m * (texture(u_nmap, interp_texcoord).rgb * 2.0 - 1.0));

	albedo = to_linear(tex.rgb);

	/* Bright from the sky, darker and warmer from the ground, so round shapes read as round. */
	up = dot(u_view_up, u_view_up) > 0.5 ? u_view_up : vec3(0.0, 1.0, 0.0);
	hemi = dot(n, up) * 0.5 + 0.5;
	sky = sky_light(u_ambient.rgb);
	ambient = mix(sky * GROUND_BOUNCE, sky, hemi);

	/* Snow settles on tops: roofs, fenders, helmets. Glass and water stay clear. */
	if (alpha >= SOLID_ALPHA)
		albedo = mix(albedo, SNOW_ALBEDO, snow_cover(to_world(interp_viewer), dot(n, up)));

	shade = sun_shadow(interp_viewer, n, u_nbones != 0 || alpha < SOLID_ALPHA ? SKINNED_SELF_SHADOW_IGNORE : 0.0);
	shade *= cloud_shadow(interp_viewer, light);
	ndl = max(dot(n, light), 0.0) * shade;

	/* A rider in shade gets no bounce from sunlit ground, keep them in step with it. */
	if (u_nbones != 0)
		ambient *= mix(SHADED_RIDER_AMBIENT, 1.0, shade);

	/* Wrapping the sun past the edge softens the hard light-to-dark line. */
	sun = clamp((dot(n, light) + SUN_WRAP) / (1.0 + SUN_WRAP), 0.0, 1.0) * shade;

	lit = albedo * (ambient + to_linear(u_diffuse) * sun * sun_boost());

	/*
	 The spec map is either a real map with the spec color set to the sun, or
	 white with the spec color set to the material, so multiplying covers both.
	*/
	s = texture(u_smap, interp_texcoord);
	power = s.a * 128.0 + 0.125;
	if (power >= 127.875)
		power = u_shininess;
	if (ndl > 0.0)
		lit += to_linear(s.rgb * u_specular_color) * sun_power() * ndl *
		       specular(n, interp_viewer, light, power) * fresnel(n, interp_viewer, 0.04) * 8.0;

	/*
	 A faint sky reflection at grazing angles. Skinned models only: scenery
	 without a spec map gets a white default that would read as snow on trees.
	*/
	if (u_nbones != 0)
		lit += sky * s.rgb * to_linear(u_specular_color) * fresnel(n, interp_viewer, 0.02) * hemi * SKY_SHEEN;

	f_fragcolor = vec4(finish_color(lit, u_fog_color, u_fog_density), coverage);
}
