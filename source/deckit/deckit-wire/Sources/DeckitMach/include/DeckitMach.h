// The Mach and bootstrap calls both ends of a surface carrier make, in C so Swift builds no mach_msg structs. One
// message shape: one port (MACH_PORT_NULL for none) and eight 64-bit words, a 64-byte note.
#include <mach/mach.h>
#include <stdint.h>
#include <sys/types.h>

// A receive right checked in under `name` in the bootstrap namespace. KERN_SUCCESS or the failure.
kern_return_t deckit_mach_check_in(const char *name, mach_port_t *out);
// A send right to the port checked in under `name`.
kern_return_t deckit_mach_look_up(const char *name, mach_port_t *out);
// Sends `words` to `destination`, moving the send right `port` along unless it is MACH_PORT_NULL; gives up after
// `timeout_ms` while the queue is full.
kern_return_t deckit_mach_send(mach_port_t destination, mach_port_t port, const uint64_t words[8], int timeout_ms);
// Waits up to `timeout_ms` for a message on `receive`: the port it carried (MACH_PORT_NULL for none), its words and
// the pid of its sender, from the audit trailer. A message of another shape is destroyed and answered
// MACH_RCV_INVALID_DATA.
kern_return_t deckit_mach_receive(
    mach_port_t receive,
    int timeout_ms,
    mach_port_t *port,
    uint64_t words[8],
    pid_t *sender
);
// Gives up one send right.
void deckit_mach_release(mach_port_t port);
// Destroys the receive right, and with it the name checked in.
void deckit_mach_end(mach_port_t receive);
