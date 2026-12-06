/*
 *  Hamlib Interface - monotonic clock for hl_usleep()
 *  Copyright (c) 2026 F4MDX
 *
 *  Written for AllMySat to replace lib/precise_time.c, which Hamlib took
 *  from flrig under the GPL 3: with this file, every part of the library
 *  AllMySat ships is under the LGPL. It provides the one function the rest
 *  of Hamlib uses, monotonic_seconds().
 *
 *   This library is free software; you can redistribute it and/or
 *   modify it under the terms of the GNU Lesser General Public
 *   License as published by the Free Software Foundation; either
 *   version 2.1 of the License, or (at your option) any later version.
 *
 *   This library is distributed in the hope that it will be useful,
 *   but WITHOUT ANY WARRANTY; without even the implied warranty of
 *   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
 *   Lesser General Public License for more details.
 *
 *   You should have received a copy of the GNU Lesser General Public
 *   License along with this library; if not, write to the Free Software
 *   Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301  USA
 */

#include "hamlib/config.h"

#if defined(_WIN32)
#include <windows.h>

/* Seconds on a clock that never goes back, for measuring delays. */
double monotonic_seconds()
{
    static LARGE_INTEGER frequency;
    LARGE_INTEGER counter;

    if (frequency.QuadPart == 0)
    {
        QueryPerformanceFrequency(&frequency);
    }

    QueryPerformanceCounter(&counter);
    return (double) counter.QuadPart / (double) frequency.QuadPart;
}

#else
#include <time.h>

/* Seconds on a clock that never goes back, for measuring delays. */
double monotonic_seconds()
{
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return (double) now.tv_sec + (double) now.tv_nsec / 1e9;
}

#endif
