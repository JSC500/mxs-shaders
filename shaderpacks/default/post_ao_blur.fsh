#version 150

/* Removes the AO noise without bleeding it across depth edges. */

in vec2 v_uv;
out vec4 f_color;

uniform sampler2D u_src, u_depth;
uniform vec2 u_dir, u_texel;
uniform float u_proj_a, u_proj_b;

/* How fast a neighbour's weight falls with its distance from the centre's, as a share of it. */
const float DEPTH_SHARPNESS = 40.0;

/* Snapped into one depth texel the same way as post_ao.fsh's view_pos, at half resolution too. */
float distance_at(vec2 uv)
{
	vec2 texel = u_texel * 0.5;

	uv = (floor(uv / texel + 0.25) + 0.5) * texel;
	return u_proj_b / (texture(u_depth, uv).r * 2.0 - 1.0 + u_proj_a);
}

/*
 Neighbours count by how far they are from the centre as a share of its distance. The raw
 depth buffer changes fastest close to the camera, so weighing by it shut the blur off on
 anything near: the AO on the bar pad and clamps in first person, a metre away, kept its
 sampling noise as a fine regular pattern, while the ground further out was smooth.
*/
void main()
{
	float center = distance_at(v_uv);
	float weight = 0.0;
	vec2 sum = vec2(0.0);
	int i;

	for (i = -3; i <= 3; i++) {
		vec2 uv = v_uv + u_dir * u_texel * float(i);
		float w = exp(-abs(distance_at(uv) - center) / center * DEPTH_SHARPNESS);

		sum += texture(u_src, uv).rg * w;
		weight += w;
	}
	f_color = vec4(sum / weight, 0.0, 1.0);
}
