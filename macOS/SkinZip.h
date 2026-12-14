#pragma once
#include <zlib.h>

// ZIP method 8 stores raw DEFLATE without the zlib wrapper.
static inline int amp_inflate(const unsigned char *src, unsigned int size,
                              unsigned char *dst, unsigned int capacity) {
    z_stream stream = {0};
    stream.next_in = (Bytef *)src;
    stream.avail_in = size;
    stream.next_out = dst;
    stream.avail_out = capacity;
    if (inflateInit2(&stream, -MAX_WBITS) != Z_OK) return 0;
    int ok = inflate(&stream, Z_FINISH) == Z_STREAM_END &&
             stream.total_out == capacity && stream.total_in == size;
    inflateEnd(&stream);
    return ok;
}
