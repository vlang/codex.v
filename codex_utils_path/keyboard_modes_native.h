// STUB: source-shaped trusted Windows installation root discovery for path-utils.
#ifndef CODEX_KEYBOARD_MODES_PATH_H
#define CODEX_KEYBOARD_MODES_PATH_H
#include <stdlib.h>
#include <stdint.h>
// STUB: retrieve one of the Rust owner's three trusted KnownFolder identifiers.
static HRESULT codex_keyboard_known_folder(int32_t index, wchar_t **path) {
    const KNOWNFOLDERID *ids[] = { &FOLDERID_ProgramFiles, &FOLDERID_ProgramFilesX86,
                                  &FOLDERID_System };
    return SHGetKnownFolderPath(ids[index], KF_FLAG_DEFAULT_PATH, /*htoken*/ NULL, path);
}

#endif
