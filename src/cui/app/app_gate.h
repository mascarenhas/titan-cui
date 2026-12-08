#ifndef TITAN_CUI_APP_GATE_H
#define TITAN_CUI_APP_GATE_H

/* Atomically reserve the process-wide single native cui.app.App slot across all
 * OS threads (constructing -> open -> destroying). Returns 1 if acquired, or 0
 * if another App is already constructing, open, or tearing down. */
int titan_cui_app_slot_try_acquire(void);
void titan_cui_app_slot_release(void);

#endif
