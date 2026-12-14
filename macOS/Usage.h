#pragma once
#include <mach/mach.h>
#include <sys/resource.h>

static inline double amp_cpu_seconds(int children) {
    struct rusage u = {0};
    if (getrusage(children ? RUSAGE_CHILDREN : RUSAGE_SELF, &u)) return -1;
    return u.ru_utime.tv_sec + u.ru_stime.tv_sec +
           (u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1000000.0;
}

static inline double amp_resident_mib(void) {
    mach_task_basic_info_data_t info;
    mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
    if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO, (task_info_t)&info, &count)
        != KERN_SUCCESS) return -1;
    return info.resident_size / 1048576.0;
}
