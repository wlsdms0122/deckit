#include "DeckitMach.h"
#include <bsm/libbsm.h>
#include <servers/bootstrap.h>
#include <string.h>

typedef struct {
    mach_msg_header_t header;
    mach_msg_body_t body;
    mach_msg_port_descriptor_t port;
    uint64_t words[8];
} deckit_mach_message;

typedef struct {
    deckit_mach_message message;
    mach_msg_audit_trailer_t trailer;
} deckit_mach_received;

kern_return_t deckit_mach_check_in(const char *name, mach_port_t *out) {
    return bootstrap_check_in(bootstrap_port, name, out);
}

kern_return_t deckit_mach_look_up(const char *name, mach_port_t *out) {
    return bootstrap_look_up(bootstrap_port, name, out);
}

kern_return_t deckit_mach_send(mach_port_t destination, mach_port_t port, const uint64_t words[8], int timeout_ms) {
    deckit_mach_message message;
    memset(&message, 0, sizeof message);
    message.header.msgh_bits = MACH_MSGH_BITS_SET(MACH_MSG_TYPE_COPY_SEND, 0, 0, MACH_MSGH_BITS_COMPLEX);
    message.header.msgh_size = sizeof message;
    message.header.msgh_remote_port = destination;
    message.body.msgh_descriptor_count = 1;
    message.port.name = port;
    message.port.disposition = MACH_MSG_TYPE_MOVE_SEND;
    message.port.type = MACH_MSG_PORT_DESCRIPTOR;
    memcpy(message.words, words, sizeof message.words);
    mach_msg_option_t options = MACH_SEND_MSG | MACH_SEND_TIMEOUT;
    return mach_msg(&message.header, options, sizeof message, 0, MACH_PORT_NULL, timeout_ms, MACH_PORT_NULL);
}

kern_return_t deckit_mach_receive(
    mach_port_t receive,
    int timeout_ms,
    mach_port_t *port,
    uint64_t words[8],
    pid_t *sender
) {
    deckit_mach_received received;
    memset(&received, 0, sizeof received);
    mach_msg_option_t options = MACH_RCV_MSG | MACH_RCV_TIMEOUT
        | MACH_RCV_TRAILER_TYPE(MACH_MSG_TRAILER_FORMAT_0) | MACH_RCV_TRAILER_ELEMENTS(MACH_RCV_TRAILER_AUDIT);
    mach_msg_header_t *header = &received.message.header;
    kern_return_t result = mach_msg(header, options, 0, sizeof received, receive, timeout_ms, MACH_PORT_NULL);
    if (result != KERN_SUCCESS) return result;
    int shaped = header->msgh_size == sizeof(deckit_mach_message)
        && (header->msgh_bits & MACH_MSGH_BITS_COMPLEX)
        && received.message.body.msgh_descriptor_count == 1
        && received.message.port.type == MACH_MSG_PORT_DESCRIPTOR;
    if (!shaped) {
        mach_msg_destroy(header);
        return MACH_RCV_INVALID_DATA;
    }
    *port = received.message.port.name;
    memcpy(words, received.message.words, sizeof received.message.words);
    *sender = audit_token_to_pid(received.trailer.msgh_audit);
    return KERN_SUCCESS;
}

void deckit_mach_release(mach_port_t port) {
    if (port != MACH_PORT_NULL) mach_port_deallocate(mach_task_self(), port);
}

void deckit_mach_end(mach_port_t receive) {
    mach_port_mod_refs(mach_task_self(), receive, MACH_PORT_RIGHT_RECEIVE, -1);
}
