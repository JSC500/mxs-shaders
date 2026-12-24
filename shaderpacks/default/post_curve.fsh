#version 150

/*
 A curved screen wraps the picture around the viewer, so a flat view shown on it bends
 straight lines and stretches the edges. Each pixel here is a point on the curved panel,
 and it shows what lies in the direction from the eye to that point, read from a flat
 view the mod has drawn just wide enough to hold the whole panel.

 Panel coordinates are mm, with the eye at the origin looking down +z at the panel's
 middle, u_distance away. The panel is an arc of u_radius about a centre behind the eye.
*/

in vec2 v_uv;
out vec4 f_color;

uniform sampler2D u_src;
uniform vec2 u_screen;		/* width along the curve, height */
uniform float u_radius, u_distance;
uniform vec2 u_tan;		/* the flat view's half extents, as tangents */

/*
 Catmull-Rom, in five bilinear reads. The bend reads the picture at nearly its own
 scale, so a plain bilinear read lands on a pixel in some places, sharp, and between
 two in others, blurred, and that drifts slowly across the screen: fine regular stripes
 on detailed textures like a bar pad or the clamps. This keeps the same sharpness
 wherever a read lands.
*/
vec3 read_sharp(vec2 uv)
{
	vec2 size = vec2(textureSize(u_src, 0));
	vec2 pos = uv * size;
	vec2 c = floor(pos - 0.5) + 0.5;
	vec2 f = pos - c;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
	vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
	vec2 w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w12 = w1 + w2;
	vec2 t0 = (c - 1.0) / size, t3 = (c + 2.0) / size, t12 = (c + w2 / w12) / size;
	vec3 sum = texture(u_src, vec2(t12.x, t0.y)).rgb * (w12.x * w0.y) +
		   texture(u_src, vec2(t0.x, t12.y)).rgb * (w0.x * w12.y) +
		   texture(u_src, t12).rgb * (w12.x * w12.y) +
		   texture(u_src, vec2(t3.x, t12.y)).rgb * (w3.x * w12.y) +
		   texture(u_src, vec2(t12.x, t3.y)).rgb * (w12.x * w3.y);
	float weight = w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y;

	/* Its small overshoot at edges must not go below black. */
	return max(sum / weight, vec3(0.0));
}

void main()
{
	float a = (v_uv.x - 0.5) * u_screen.x / u_radius;
	vec3 p = vec3(u_radius * sin(a), (v_uv.y - 0.5) * u_screen.y, u_distance - u_radius * (1.0 - cos(a)));
	vec2 uv = p.xy / (p.z * u_tan) * 0.5 + 0.5;

	f_color = vec4(read_sharp(clamp(uv, vec2(0.0), vec2(1.0))), 1.0);
}
