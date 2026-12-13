#ifndef ShahanDensity_Bridging_Header_h
#define ShahanDensity_Bridging_Header_h

#include "vm_unaligned_copy_switch_race.h"
#include "helpers.h"

void do_respring(void);

// 0 = process matched and died, 1 = no such process, -1 = spawn failed
int kill_process(const char *name);

#endif
