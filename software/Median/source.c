#include "system.h"
#include "io.h"
#include "alt_types.h"
#include "altera_avalon_jtag_uart_regs.h"

#include <stdio.h>

#ifndef SRAM_CONTROLLER_0_BASE
#define SRAM_CONTROLLER_0_BASE 0x00080000u
#endif

#ifndef SRAM_CONTROLLER_0_SPAN
#define SRAM_CONTROLLER_0_SPAN 0x00080000u
#endif

#ifndef MEDIAN_AVALON_WRAPPER_0_BASE
#define MEDIAN_AVALON_WRAPPER_0_BASE 0x00101010u
#endif

#define MEDIAN_REG_DIM     0
#define MEDIAN_REG_PIXEL   1
#define MEDIAN_REG_STATUS  2

#define MEDIAN_STATUS_DONE     0x00000001u
#define MEDIAN_STATUS_IN_READY 0x00000002u
#define MEDIAN_STATUS_OVERFLOW 0x00000004u

#define MEDIAN_PIXEL_VALUE_MASK 0x000000ffu
#define MEDIAN_PIXEL_VALID      0x00000100u
#define MEDIAN_PIXEL_OVERFLOW   0x00000200u

#define SRAM_IMAGE_OFFSET 0x00020000u
#define SRAM_IMAGE_LIMIT  0x00040000u
#define SRAM_TEST_OFFSET  SRAM_IMAGE_OFFSET

#define MAX_WIDTH  1024u
#define LINE_LEN   48
#define WAIT_TIMEOUT 1000000u
#define HEX_OUTPUT_BYTES_PER_LINE 256u

static const char HEX_DIGITS[] = "0123456789abcdef";

static void sram_write8(alt_u32 offset, alt_u8 value)
{
    IOWR_8DIRECT(SRAM_CONTROLLER_0_BASE, offset, value);
}

static alt_u8 sram_read8(alt_u32 offset)
{
    return IORD_8DIRECT(SRAM_CONTROLLER_0_BASE, offset);
}

static int starts_with(const char *s, const char *prefix)
{
    while (*prefix != '\0') {
        if (*s != *prefix) {
            return 0;
        }
        ++s;
        ++prefix;
    }
    return 1;
}

static int hex_value(int c)
{
    if (c >= '0' && c <= '9') {
        return c - '0';
    }
    if (c >= 'a' && c <= 'f') {
        return c - 'a' + 10;
    }
    if (c >= 'A' && c <= 'F') {
        return c - 'A' + 10;
    }
    return -1;
}

static int parse_dec(const char *s, alt_u32 *value)
{
    alt_u32 v = 0u;
    int seen = 0;

    while (*s == ' ' || *s == '\t') {
        ++s;
    }

    while (*s >= '0' && *s <= '9') {
        v = v * 10u + (alt_u32)(*s - '0');
        seen = 1;
        ++s;
    }

    if (!seen) {
        return 0;
    }

    *value = v;
    return 1;
}

static int read_char_blocking(void)
{
    alt_u32 data;

    while (1) {
        do {
            data = IORD_ALTERA_AVALON_JTAG_UART_DATA(JTAG_UART_0_BASE);
        } while ((data & ALTERA_AVALON_JTAG_UART_DATA_RVALID_MSK) == 0u);

        return (int)(data & ALTERA_AVALON_JTAG_UART_DATA_DATA_MSK);
    }
}

static int read_line(char *line, int max_len)
{
    int c;
    int n = 0;

    while (1) {
        c = read_char_blocking();
        if (c == '\r') {
            continue;
        }
        if (c == '\n') {
            line[n] = '\0';
            return n;
        }
        if (n < max_len - 1) {
            line[n++] = (char)c;
        }
    }
}

static int sram_self_test(void)
{
    alt_u32 i;
    alt_u8 expected;
    alt_u8 got;

    for (i = 0u; i < 128u; ++i) {
        sram_write8(SRAM_TEST_OFFSET + i, (alt_u8)(i ^ 0x5au));
    }

    for (i = 0u; i < 128u; ++i) {
        expected = (alt_u8)(i ^ 0x5au);
        got = sram_read8(SRAM_TEST_OFFSET + i);
        if (got != expected) {
            printf("ERROR SRAM at +0x%lx exp=%02x got=%02x\n",
                   (unsigned long)i, expected, got);
            return 0;
        }
    }

    printf("SRAM_OK\n");
    return 1;
}

static int read_header(alt_u32 *width, alt_u32 *height)
{
    char line[LINE_LEN];
    int got_width = 0;
    int got_height = 0;

    while (!got_width || !got_height) {
        read_line(line, LINE_LEN);
        if (starts_with(line, "WIDTH ")) {
            got_width = parse_dec(line + 6, width);
            printf("WIDTH_OK %lu\n", (unsigned long)*width);
        } else if (starts_with(line, "HEIGHT ")) {
            got_height = parse_dec(line + 7, height);
            printf("HEIGHT_OK %lu\n", (unsigned long)*height);
        }
    }

    return 1;
}

static int wait_begin_input(void)
{
    char line[LINE_LEN];

    while (1) {
        read_line(line, LINE_LEN);
        if (starts_with(line, "BEGIN_INPUT")) {
            printf("BEGIN_INPUT_OK\n");
            return 1;
        }
    }
}

static int receive_image_to_sram(alt_u32 width, alt_u32 height)
{
    alt_u32 total = width * height;
    alt_u32 count = 0u;
    alt_u8 value;
    int hi = -1;
    int hv;
    int c;

    while (count < total) {
        c = read_char_blocking();
        hv = hex_value(c);
        if (hv < 0) {
            continue;
        }

        if (hi < 0) {
            hi = hv;
        } else {
            value = (alt_u8)((hi << 4) | hv);
            sram_write8(SRAM_IMAGE_OFFSET + count, value);
            ++count;
            hi = -1;
        }
    }

    printf("RX_OK %lu\n", (unsigned long)count);
    return 1;
}

static int validate_image_shape(alt_u32 width, alt_u32 height)
{
    alt_u32 total;

    if (width == 0u || height == 0u || width > MAX_WIDTH || height > 2047u) {
        printf("ERROR bad image size %lu x %lu\n",
               (unsigned long)width, (unsigned long)height);
        return 0;
    }

    total = width * height;
    if (total > SRAM_IMAGE_LIMIT) {
        printf("ERROR image too large: %lu bytes, limit %lu bytes\n",
               (unsigned long)total, (unsigned long)SRAM_IMAGE_LIMIT);
        return 0;
    }

    return 1;
}

static int wait_median_input_ready(void)
{
    alt_u32 timeout;

    for (timeout = 0u; timeout < WAIT_TIMEOUT; ++timeout) {
        if ((IORD(MEDIAN_AVALON_WRAPPER_0_BASE, MEDIAN_REG_STATUS) &
             MEDIAN_STATUS_IN_READY) != 0u) {
            return 1;
        }
    }

    return 0;
}

static void flush_hex_line(char *line, alt_u32 *line_bytes)
{
    if (*line_bytes == 0u) {
        return;
    }

    line[*line_bytes * 2u] = '\0';
    printf("%s\n", line);
    *line_bytes = 0u;
}

static void emit_hex_byte(alt_u8 value, char *line, alt_u32 *line_bytes)
{
    alt_u32 pos = *line_bytes * 2u;

    line[pos] = HEX_DIGITS[(value >> 4) & 0x0f];
    line[pos + 1u] = HEX_DIGITS[value & 0x0f];
    ++(*line_bytes);

    if (*line_bytes >= HEX_OUTPUT_BYTES_PER_LINE) {
        flush_hex_line(line, line_bytes);
    }
}

static int read_one_output_if_valid(alt_u32 *output_count, alt_u8 *value)
{
    alt_u32 word = IORD(MEDIAN_AVALON_WRAPPER_0_BASE, MEDIAN_REG_PIXEL);

    if ((word & MEDIAN_PIXEL_OVERFLOW) != 0u) {
        printf("WARN_OUTPUT_OVERFLOW\n");
    }

    if ((word & MEDIAN_PIXEL_VALID) == 0u) {
        return 0;
    }

    *value = (alt_u8)(word & MEDIAN_PIXEL_VALUE_MASK);
    ++(*output_count);
    return 1;
}

static int run_median_from_sram_to_console(alt_u32 width, alt_u32 height)
{
    alt_u32 i;
    alt_u32 total = width * height;
    alt_u32 output_count = 0u;
    alt_u32 timeout = 0u;
    alt_u32 dim_word = ((height & 0x7ffu) << 11) | (width & 0x7ffu);
    alt_u8 filtered;
    char hex_line[(HEX_OUTPUT_BYTES_PER_LINE * 2u) + 1u];
    alt_u32 hex_line_bytes = 0u;

    (void)IORD(MEDIAN_AVALON_WRAPPER_0_BASE, MEDIAN_REG_PIXEL);
    IOWR(MEDIAN_AVALON_WRAPPER_0_BASE, MEDIAN_REG_DIM, dim_word);
    IOWR(MEDIAN_AVALON_WRAPPER_0_BASE, MEDIAN_REG_STATUS, 1u);

    for (i = 0u; i < total; ++i) {
        if (!wait_median_input_ready()) {
            printf("ERROR median input timeout at pixel %lu\n",
                   (unsigned long)i);
            return 0;
        }

        IOWR(MEDIAN_AVALON_WRAPPER_0_BASE,
             MEDIAN_REG_PIXEL,
             (alt_u32)sram_read8(SRAM_IMAGE_OFFSET + i));

        while (read_one_output_if_valid(&output_count, &filtered)) {
            emit_hex_byte(filtered, hex_line, &hex_line_bytes);
            if (output_count >= total) {
                break;
            }
        }
    }

    while (output_count < total && timeout < WAIT_TIMEOUT) {
        if (read_one_output_if_valid(&output_count, &filtered)) {
            emit_hex_byte(filtered, hex_line, &hex_line_bytes);
            timeout = 0u;
        } else {
            ++timeout;
        }
    }

    flush_hex_line(hex_line, &hex_line_bytes);

    if (output_count != total) {
        printf("ERROR captured %lu/%lu pixels\n",
               (unsigned long)output_count, (unsigned long)total);
        return 0;
    }

    if ((IORD(MEDIAN_AVALON_WRAPPER_0_BASE, MEDIAN_REG_STATUS) &
         MEDIAN_STATUS_OVERFLOW) != 0u) {
        printf("WARN sticky output overflow flag set\n");
        return 0;
    }

    return 1;
}

int main(void)
{
    alt_u32 width = 0u;
    alt_u32 height = 0u;

    printf("NIOS_MEDIAN_STREAM_READY\n");
    printf("SRAM_IMAGE_OFFSET 0x%lx\n", (unsigned long)SRAM_IMAGE_OFFSET);

    if (!sram_self_test()) {
        return 1;
    }

    if (!read_header(&width, &height) ||
        !validate_image_shape(width, height) ||
        !wait_begin_input() ||
        !receive_image_to_sram(width, height)) {
        return 1;
    }

    printf("BEGIN_HEX\n");
    if (!run_median_from_sram_to_console(width, height)) {
        printf("END_HEX_WITH_WARNINGS\n");
        return 1;
    }
    printf("END_HEX\n");

    return 0;
}
