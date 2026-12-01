// Copyright 2026 ZOOMsoft GmbH. Licensed under Apache-2.0.
#ifndef ZOOMSOFT_DATEIZUGRIFF_H
#define ZOOMSOFT_DATEIZUGRIFF_H

#include <dirent.h>
#include <errno.h>
#include <stddef.h>
#include <unistd.h>

typedef enum {
    ZS_DATEIEN_UNBEKANNT = -1,
    ZS_DATEIEN_AUS = 0,
    ZS_DATEIEN_EIN = 1
} ZSDateizugriff;

// Test the directories relevant to file transfer without listing, reading or
// changing their contents. This is not a general Full Disk Access API. It can
// cause Files & Folders consent prompts and must follow an explicit user action.
static inline ZSDateizugriff zs_dateizugriff(const char *const *paths, size_t count) {
    size_t available = 0;
    int denied = 0, unknown = 0;
    for (size_t index = 0; index < count; ++index) {
        if (!paths[index]) { unknown = 1; continue; }
        DIR *directory = opendir(paths[index]);
        if (!directory) {
            if (errno == EACCES || errno == EPERM) { denied = 1; }
            else if (errno != ENOENT) { unknown = 1; }
            continue;
        }
        closedir(directory);
        if (access(paths[index], R_OK | W_OK | X_OK) == 0) { ++available; }
        else if (errno == EACCES || errno == EPERM) { denied = 1; }
        else { unknown = 1; }
    }
    if (denied) { return ZS_DATEIEN_AUS; }
    return available && !unknown ? ZS_DATEIEN_EIN : ZS_DATEIEN_UNBEKANNT;
}

#endif
