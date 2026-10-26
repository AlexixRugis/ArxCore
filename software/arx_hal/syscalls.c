// newlib system calls
#include <sys/stat.h>
#include <errno.h>
#include <stdint.h>

// Devices defined by the application
extern volatile int* out;
extern volatile int* timer;

volatile uint32_t* jtag_uart_data = (volatile uint32_t*)0x60000000;
volatile uint32_t* jtag_uart_status = (volatile uint32_t*)0x60000004;

char out_buf[2048];
unsigned int out_ind = 0;

// Heap pointer (_end comes from the linker script)
extern char _end;
static char* heap_ptr = &_end;

// ============================================
// Required by newlib
// ============================================

// Character output (printf, puts, ...)
int _write(int file, char *ptr, int len) {
    for (int i = 0; i < len; i++) {
        while (((*jtag_uart_status) >> 16) == 0);
        *jtag_uart_data = ptr[i];
        //out_buf[out_ind++] = ptr[i];
    }
    return len;
}

// Character input (not supported)
int _read(int file, char *ptr, int len) {
    return 0;  // no input
}

// Heap (malloc)
void *_sbrk(int incr) {
    char* prev = heap_ptr;
    // End of the heap
    char* heap_end = (char*)0x20004000;
    
    if (heap_ptr + incr > heap_end) {
        errno = ENOMEM;
        return (void*)-1;
    }
    heap_ptr += incr;
    return prev;
}

// ============================================
// Stubs
// ============================================
int _close(int file) { return -1; }
int _fstat(int file, struct stat *st) { 
    st->st_mode = S_IFCHR;
    return 0;
}
int _isatty(int file) { return 1; }
int _lseek(int file, int ptr, int dir) { return 0; }
void _exit(int status) { while (1); }

// ============================================
// C++ support
// ============================================
void __attribute__((weak)) _init(void) {}
void __attribute__((weak)) _fini(void) {}