#pragma once

/*
 The frame profiler: GPU and CPU time per stage of a frame. Each mark starts a stage that
 runs to the next mark. GPU times come from timestamp queries read a few frames later, so
 measuring never waits on the GPU. Off, a mark costs a branch.
*/

void prof_init(PROC (WINAPI *get_proc)(LPCSTR));
void prof_context_lost(void);
void prof_enable(BOOL on);
BOOL prof_enabled(void);

/* name must stay valid: a string literal. */
void prof_mark(const char *name);
/* Closes the frame: call it last thing before the buffers are swapped. */
void prof_frame_end(void);

/* The latest averages, one line each, for the overlay. */
int prof_lines(const char *const **lines);
/* Writes the latest averages to the log. */
void prof_log(void);
