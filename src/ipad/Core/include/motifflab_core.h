// music-core as a native library (NativeAOT) for the iPad app (decision record 0019). The functions are the facade of
// decision record 0020, exported by ../Exports.cs. Every returned string is UTF-8 JSON owned by the caller: free it with
// ml_free. A failure returns {"error": "...", "message": "..."} (docs/facade-contract.md lists the codes). Call them from
// one thread at a time.
#ifndef MOTIFFLAB_CORE_H
#define MOTIFFLAB_CORE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// The facade's version: {"contract": n, "projectFile": n, "runtime": ".NET 10.0.x; ios-arm64; NativeAOT", "reader": "vector n"}.
char *ml_version(void);

// Opens a MIDI or MusicXML file as a new project, a project file (.motiff.json), a PDF or a recording, and returns
// {"piece": n, "project": {...}, "summary": {...}} ("document" or "recording" for a piece without notes); `request` is an optional JSON object
// ({"language": "ru", "id": "...", "now": "..."}) or NULL.
char *ml_open(const char *file_name, const uint8_t *data, int32_t length, const char *request);

// Runs one call by name ("phrases", "select", "notation", "playback", "project.save", ...) on an open piece, or on
// piece 0 for the calls that need none; the calls and where each is answered: docs/facade-contract.md.
// `request` is the call's JSON object or NULL.
char *ml_call(int32_t piece, const char *name, const char *request);

// Forgets an open piece; 1 when it was open, 0 when it was not.
int32_t ml_close(int32_t piece);

// Frees a string returned by any function above.
void ml_free(char *text);

#ifdef __cplusplus
}
#endif

#endif
