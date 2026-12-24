/*
 The frame profiler. A mark records a GPU timestamp (glQueryCounter) and the CPU clock,
 and starts a stage that lasts until the next mark. A frame's queries are read back
 PROF_SLOTS frames later, when the GPU has long passed them, so the profiler never makes
 the CPU wait for the GPU. Stages are averaged over PROF_WINDOW frames.

 A GPU stage is the time between two timestamps: how far the GPU got through the frame's
 work in that stretch. A CPU stage is the time the render thread spent between the two
 marks: the game's own submission plus the mod's work in its hooks. "outside drawing" is
 the CPU time from one frame's end to the next frame's first draw: the game's physics and
 logic, and the frame limiter's wait.
*/
#include "common.h"
#include "prof.h"
#include <string.h>

typedef unsigned int GLenum, GLuint;
typedef int GLint, GLsizei;
typedef unsigned long long GLuint64;

#define GL_TIMESTAMP 0x8E28
#define GL_QUERY_RESULT 0x8866
#define GL_QUERY_RESULT_AVAILABLE 0x8867

#define PROF_SLOTS 4		/* frames in flight before a frame's queries are read */
#define PROF_MARKS 48		/* marks in one frame */
#define PROF_STAGES 48		/* distinct stage names */
#define PROF_WINDOW 60		/* frames per average */
#define PROF_LINE 96

static void (WINAPI *gl_GenQueries)(GLsizei, GLuint *);
static void (WINAPI *gl_DeleteQueries)(GLsizei, const GLuint *);
static void (WINAPI *gl_QueryCounter)(GLuint, GLenum);
static void (WINAPI *gl_GetQueryObjectiv)(GLuint, GLenum, GLint *);
static void (WINAPI *gl_GetQueryObjectui64v)(GLuint, GLenum, GLuint64 *);

typedef struct {
	int count;
	BOOL pending;		/* closed, its queries not read yet */
	const char *name[PROF_MARKS];
	GLuint query[PROF_MARKS];
	long long cpu[PROF_MARKS];
	long long outside;	/* CPU time before its first mark */
} prof_frame;

typedef struct {
	const char *name;
	double gpu_ns, cpu_ticks;
	int place, of;	/* its mark's place in the frame with the most marks it was in, and their count */
} prof_stage;

static BOOL g_loaded, g_on, g_have_queries, g_open;
static prof_frame g_frames[PROF_SLOTS];
static int g_slot;
static long long g_last_end, g_window_start;

static prof_stage g_stages[PROF_STAGES];
static int g_stage_count, g_window_frames, g_dropped;
static double g_gpu_total, g_cpu_total, g_outside_total;

static char g_text[PROF_STAGES + 4][PROF_LINE];
static const char *g_line_ptr[PROF_STAGES + 4];
static int g_line_count;

void prof_init(PROC (WINAPI *get_proc)(LPCSTR))
{
	gl_GenQueries = (void (WINAPI *)(GLsizei, GLuint *))get_proc("glGenQueries");
	gl_DeleteQueries = (void (WINAPI *)(GLsizei, const GLuint *))get_proc("glDeleteQueries");
	gl_QueryCounter = (void (WINAPI *)(GLuint, GLenum))get_proc("glQueryCounter");
	gl_GetQueryObjectiv = (void (WINAPI *)(GLuint, GLenum, GLint *))get_proc("glGetQueryObjectiv");
	gl_GetQueryObjectui64v = (void (WINAPI *)(GLuint, GLenum, GLuint64 *))get_proc("glGetQueryObjectui64v");
	g_loaded = gl_GenQueries && gl_DeleteQueries && gl_QueryCounter && gl_GetQueryObjectiv && gl_GetQueryObjectui64v;
	if (!g_loaded)
		log_msg("profiler: no timestamp queries, GPU times unavailable");
	g_have_queries = FALSE;
}

/* The queries went with the context. */
void prof_context_lost(void)
{
	g_have_queries = FALSE;
	g_open = FALSE;
	memset(g_frames, 0, sizeof g_frames);
}

static void reset_window(void)
{
	LARGE_INTEGER now;
	int i;

	for (i = 0; i < g_stage_count; i++)
		g_stages[i].gpu_ns = g_stages[i].cpu_ticks = 0.0;
	g_window_frames = g_dropped = 0;
	g_gpu_total = g_cpu_total = g_outside_total = 0.0;
	QueryPerformanceCounter(&now);
	g_window_start = now.QuadPart;
}

void prof_enable(BOOL on)
{
	int i;

	if (on == g_on)
		return;
	g_on = on;
	g_open = FALSE;
	for (i = 0; i < PROF_SLOTS; i++)
		g_frames[i].pending = FALSE;
	g_stage_count = g_line_count = 0;
	g_last_end = 0;
	reset_window();
}

BOOL prof_enabled(void)
{
	return g_on;
}

static prof_stage *stage(const char *name)
{
	int i;

	for (i = 0; i < g_stage_count; i++)
		if (g_stages[i].name == name || !strcmp(g_stages[i].name, name))
			return &g_stages[i];
	if (g_stage_count == PROF_STAGES)
		return NULL;
	g_stages[g_stage_count].name = name;
	g_stages[g_stage_count].gpu_ns = g_stages[g_stage_count].cpu_ticks = 0.0;
	g_stages[g_stage_count].place = g_stages[g_stage_count].of = 0;
	return &g_stages[g_stage_count++];
}

static void make_lines(void)
{
	LARGE_INTEGER now, rate;
	double ms_per_tick, n = g_window_frames, fps, sum_gpu = 0.0;
	int order[PROF_STAGES], i, j;

	/* In race frame order, not the order stages first showed up in: menus draw only some of them. */
	for (i = 0; i < g_stage_count; i++) {
		double at = g_stages[i].of ? (double)g_stages[i].place / g_stages[i].of : 1.0;

		for (j = i; j > 0; j--) {
			const prof_stage *o = &g_stages[order[j - 1]];

			if ((o->of ? (double)o->place / o->of : 1.0) <= at)
				break;
			order[j] = order[j - 1];
		}
		order[j] = i;
	}

	QueryPerformanceCounter(&now);
	QueryPerformanceFrequency(&rate);
	ms_per_tick = 1000.0 / rate.QuadPart;
	fps = now.QuadPart > g_window_start ? n * rate.QuadPart / (double)(now.QuadPart - g_window_start) : 0.0;

	g_line_count = 0;
	sprintf_s(g_text[g_line_count++], PROF_LINE, "%.1f fps, %.2f ms a frame\tGPU ms\tCPU ms", fps, fps > 0.0 ? 1000.0 / fps : 0.0);
	for (i = 0; i < g_stage_count && g_line_count < PROF_STAGES + 2; i++) {
		const prof_stage *s = &g_stages[order[i]];

		sum_gpu += s->gpu_ns;
		sprintf_s(g_text[g_line_count++], PROF_LINE, "%s\t%.2f\t%.2f", s->name,
			  s->gpu_ns / n / 1e6, s->cpu_ticks / n * ms_per_tick);
	}
	sprintf_s(g_text[g_line_count++], PROF_LINE, "outside drawing (game logic, waiting)\t-\t%.2f", g_outside_total / n * ms_per_tick);
	sprintf_s(g_text[g_line_count++], PROF_LINE, "frame total%s\t%.2f\t%.2f",
		  g_dropped ? " (some frames not read)" : "", g_gpu_total / n / 1e6, (g_cpu_total + g_outside_total) / n * ms_per_tick);
	for (i = 0; i < g_line_count; i++)
		g_line_ptr[i] = g_text[i];
}

/* Reads a closed frame whose queries the GPU has passed. */
static void collect(prof_frame *f)
{
	GLuint64 t[PROF_MARKS];
	GLint ready = 0;
	int i;

	f->pending = FALSE;
	if (f->count < 2)
		return;
	gl_GetQueryObjectiv(f->query[f->count - 1], GL_QUERY_RESULT_AVAILABLE, &ready);
	if (!ready) {
		g_dropped++;
		return;
	}
	for (i = 0; i < f->count; i++)
		gl_GetQueryObjectui64v(f->query[i], GL_QUERY_RESULT, &t[i]);
	for (i = 0; i + 1 < f->count; i++) {
		prof_stage *s = stage(f->name[i]);

		if (!s)
			continue;
		s->gpu_ns += (double)(t[i + 1] - t[i]);
		s->cpu_ticks += (double)(f->cpu[i + 1] - f->cpu[i]);
		if (f->count >= s->of) {
			s->place = i;
			s->of = f->count;
		}
	}
	g_gpu_total += (double)(t[f->count - 1] - t[0]);
	g_cpu_total += (double)(f->cpu[f->count - 1] - f->cpu[0]);
	g_outside_total += (double)f->outside;
	if (++g_window_frames == PROF_WINDOW) {
		make_lines();
		reset_window();
	}
}

void prof_mark(const char *name)
{
	prof_frame *f;
	LARGE_INTEGER now;

	if (!g_on || !g_loaded)
		return;
	if (!g_have_queries) {
		int i;

		for (i = 0; i < PROF_SLOTS; i++)
			gl_GenQueries(PROF_MARKS, g_frames[i].query);
		g_have_queries = TRUE;
	}
	QueryPerformanceCounter(&now);
	f = &g_frames[g_slot];
	if (!g_open) {
		/* The slot's last frame is PROF_SLOTS frames old: read it before reusing its queries. */
		if (f->pending)
			collect(f);
		f->count = 0;
		f->outside = g_last_end ? now.QuadPart - g_last_end : 0;
		g_open = TRUE;
	}
	if (f->count == PROF_MARKS)
		return;
	f->name[f->count] = name;
	f->cpu[f->count] = now.QuadPart;
	gl_QueryCounter(f->query[f->count], GL_TIMESTAMP);
	f->count++;
}

void prof_frame_end(void)
{
	LARGE_INTEGER now;

	if (!g_on || !g_loaded)
		return;
	prof_mark("end");
	g_frames[g_slot].pending = TRUE;
	g_open = FALSE;
	g_slot = (g_slot + 1) % PROF_SLOTS;
	QueryPerformanceCounter(&now);
	g_last_end = now.QuadPart;
}

int prof_lines(const char *const **lines)
{
	*lines = g_line_ptr;
	return g_on ? g_line_count : 0;
}

void prof_log(void)
{
	char line[PROF_LINE];
	int i;

	if (!g_on || !g_line_count)
		return;
	log_msg("profile, averaged over %d frames (stage, GPU ms, CPU ms):", PROF_WINDOW);
	for (i = 0; i < g_line_count; i++) {
		char *p;

		strcpy_s(line, sizeof line, g_text[i]);
		for (p = line; *p; p++)
			if (*p == '\t')
				*p = '|';
		log_msg("  %s", line);
	}
}
