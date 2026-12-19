#pragma once
#include <stddef.h>
#include <time.h>

struct tm {
    int tm_sec;
    int tm_min;
    int tm_hour;
    int tm_mday;
    int tm_mon;
    int tm_year;
    int tm_wday;
    int tm_yday;
    int tm_isdst;
};

static inline time_t time(time_t* t) {
    if (t) *t = 0;
    return 0;
}

static inline struct tm* localtime_r(const time_t*, struct tm* result) {
    if (result) *result = {};
    return result;
}
