#include "app_gate.h"

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>

static volatile LONG titan_cui_app_slot = 0;

int titan_cui_app_slot_try_acquire(void) {
    return InterlockedCompareExchange(&titan_cui_app_slot, 1, 0) == 0 ? 1 : 0;
}

void titan_cui_app_slot_release(void) {
    InterlockedExchange(&titan_cui_app_slot, 0);
}
#else
static int titan_cui_app_slot = 0;

int titan_cui_app_slot_try_acquire(void) {
    int expected = 0;
    return __atomic_compare_exchange_n(
        &titan_cui_app_slot, &expected, 1, 0,
        __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE) ? 1 : 0;
}

void titan_cui_app_slot_release(void) {
    __atomic_store_n(&titan_cui_app_slot, 0, __ATOMIC_RELEASE);
}
#endif
