#version 150

/* Ambient occlusion from the depth buffer, at half resolution. */

in vec2 v_uv;
out vec4 f_color;

uniform sampler2D u_depth;
uniform vec2 u_texel;
uniform float u_proj_a, u_proj_b, u_fx, u_fy;
uniform vec3 u_sun;
uniform float u_night;
uniform float u_contact_size;	/* the Contact Shadow Size setting, 1 at 100 */

const int SAMPLES = 12;
const float RADIUS = 0.7;	/* meters */
const float FADE_START = 30.0, FADE_END = 80.0;	/* meters */
const float INTENSITY = 1.4;
const float CONTACT_END = 40.0;
const float CONTACT_MIN_FACING = 0.35, CONTACT_FULL_FACING = 0.6;	/* cos of the light off the normal */

/*
 This pass is half resolution, so its pixels fall exactly on the border between two
 depth texels, and rounding picks one or the other, flipping at fixed columns and rows.
 Rebuilding from the point asked for rather than the texel read put the surface off by
 half a texel there: where depth changes fast across the screen, as on ground right
 under the camera, the normals tilted along those columns and drew thin lines of AO,
 vertical with a fallen rider's rolled camera. So the read snaps to a texel's centre,
 and the position is rebuilt from that same centre. The snap leans a quarter texel the
 same way everywhere: left to rounding at the border, the texel it chose still flipped from
 column to column, and the AO on close surfaces kept faint lines one pixel of this pass
 apart. u_texel is this pass's texel, two of the depth buffer's.
*/
vec3 view_pos(vec2 uv)
{
	vec2 texel = u_texel * 0.5;
	float z;
	vec2 ndc;

	uv = (floor(uv / texel + 0.25) + 0.5) * texel;
	z = -u_proj_b / (texture(u_depth, uv).r * 2.0 - 1.0 + u_proj_a);
	ndc = uv * 2.0 - 1.0;

	return vec3(-ndc.x * z / u_fx, -ndc.y * z / u_fy, z);
}

/*
 Takes the smaller step on each axis so normals stay clean across object edges.
 The step spans several texels: over a single one, depth buffer precision shows
 up as stairs on flat ground, which reads as lines of false occlusion.
*/
vec3 view_normal(vec3 p)
{
	vec2 step = u_texel * 3.0;
	vec3 l = p - view_pos(v_uv - vec2(step.x, 0.0));
	vec3 r = view_pos(v_uv + vec2(step.x, 0.0)) - p;
	vec3 d = p - view_pos(v_uv - vec2(0.0, step.y));
	vec3 u = view_pos(v_uv + vec2(0.0, step.y)) - p;

	return normalize(cross(abs(l.z) < abs(r.z) ? l : r, abs(d.z) < abs(u.z) ? d : u));
}

/*
 A short march toward the sun through the depth buffer. It picks up detail too
 small for the shadow maps, like tyres meeting the ground.
*/
float contact_shadow(vec3 p, vec3 n, float noise)
{
	const int STEPS = 16;
	float dist = -p.z, reach = (0.8 + dist * 0.01) * u_contact_size;
	float thickness = 0.5 + dist * 0.02, facing;
	float bias = 0.025 + dist * 0.005;	/* above the depth buffer's stairs on flat ground */
	float occlusion = 0.0;
	vec3 sun = normalize(u_sun);
	vec3 start = p + n * bias;
	int i;

	if (dist > CONTACT_END || u_night >= 1.0 || u_contact_size <= 0.0)
		return 1.0;
	/*
	 A light close to parallel with the surface makes this march meaningless: the ray runs
	 along the surface, so every step lands inside its own thickness window and the whole
	 reach counts as an occluder. The result is a broad dark area whose boundary is where
	 the reach ends - hard, stepped by the half resolution buffer, and fixed to the screen,
	 so it slides with the camera and looks like the shading being culled before it leaves
	 the view. It is not a night effect: it follows the game's light, and a track lit by low
	 lights keeps that light at every Time of Day, because the clock only moves the mod's own
	 sun. Close to grazing there is nothing for a 16 step march to prove, so leave it alone.
	*/
	facing = dot(n, normalize(u_sun));
	if (facing < CONTACT_MIN_FACING)
		return 1.0;

	for (i = 1; i <= STEPS; i++) {
		/*
		 Each pixel steps from its own offset: the same 16 steps everywhere put the hits in
		 bands that showed as a regular pattern in the shadow. The blur evens out the noise.
		*/
		float t = (float(i) - noise) / float(STEPS);
		vec3 q = start + sun * t * reach;
		vec2 uv = vec2(-q.x * u_fx, -q.y * u_fy) / q.z * 0.5 + 0.5;
		float d;

		/* Past the screen's edge the depth texture only repeats its border. */
		if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0))))
			break;
		d = view_pos(uv).z - q.z;

		/* The further along the hit, the softer: no hard edge for the blur to fight. */
		if (d > bias && d < thickness)
			occlusion = max(occlusion, 1.0 - t * t);
	}
	return 1.0 - occlusion * smoothstep(CONTACT_MIN_FACING, CONTACT_FULL_FACING, facing) *
		(1.0 - smoothstep(CONTACT_END * 0.6, CONTACT_END, dist)) * (1.0 - u_night);
}

void main()
{
	const float golden = 2.39996323;
	vec3 p, n;
	vec2 radius;
	float dist, noise, sum = 0.0;
	int i;

	f_color = vec4(1.0);
	if (texture(u_depth, v_uv).r >= 1.0)
		return;

	p = view_pos(v_uv);
	dist = -p.z;
	if (dist > FADE_END)
		return;
	n = view_normal(p);

	radius = vec2(u_fx, u_fy) * 0.5 * RADIUS / dist;
	noise = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));

	for (i = 0; i < SAMPLES; i++) {
		float t = (float(i) + 0.5) / float(SAMPLES);
		float angle = float(i) * golden + noise * 6.2831853;
		vec2 uv = v_uv + vec2(cos(angle), sin(angle)) * radius * sqrt(t);
		vec3 v;
		float vv;

		/*
		 Off the screen there is nothing to sample: the depth texture repeats its border there.
		 With the camera at the ground, a fallen rider in first person, the radius spans the
		 screen several times and nearly every sample lands outside. (The vertical lines seen
		 there came from texel borders, see view_pos.)
		*/
		if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0))))
			continue;
		v = view_pos(uv) - p;
		vv = dot(v, v);

		/* Ignore samples far beyond the radius, they are different objects. */
		sum += max(dot(v, n) - (0.01 + 0.008 * dist), 0.0) / (vv + 0.01) *
		       (1.0 - smoothstep(RADIUS * RADIUS, RADIUS * RADIUS * 4.0, vv));
	}

	sum = clamp(1.0 - sum * 2.0 * RADIUS * INTENSITY / float(SAMPLES), 0.0, 1.0);
	f_color = vec4(mix(sum, 1.0, smoothstep(FADE_START, FADE_END, dist)), contact_shadow(p, n, noise), 0.0, 1.0);
}
