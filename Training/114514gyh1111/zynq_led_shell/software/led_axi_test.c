#include <string.h>

#include "letter_shell/shell.h"
#include "xgpio.h"
#include "xil_printf.h"
#include "xparameters.h"

#define LED_CHANNEL 1U

static XGpio led_gpio;
static Shell shell;
static char shell_buffer[512];
static u32 led_state;

static signed short shell_write(char *data, unsigned short len)
{
    unsigned short i;

    for (i = 0; i < len; i++) {
        outbyte(data[i]);
    }

    return (signed short)len;
}

static signed short shell_read(char *data, unsigned short len)
{
    (void)len;
    data[0] = inbyte();
    return 1;
}

static void led_write(u32 value)
{
    led_state = value & 0x1U;
    XGpio_DiscreteWrite(&led_gpio, LED_CHANNEL, led_state);
}

static void led_print_usage(void)
{
    xil_printf("usage: led on|off|toggle|status\r\n");
}

static int led_command(int argc, char *argv[])
{
    if (argc < 2 || strcmp(argv[1], "status") == 0) {
        xil_printf("PL red LED (W14) is %s\r\n",
                   led_state ? "ON" : "OFF");
        led_print_usage();
        return 0;
    }

    if (strcmp(argv[1], "on") == 0 || strcmp(argv[1], "1") == 0) {
        led_write(1U);
        xil_printf("LED on\r\n");
    } else if (strcmp(argv[1], "off") == 0 || strcmp(argv[1], "0") == 0) {
        led_write(0U);
        xil_printf("LED off\r\n");
    } else if (strcmp(argv[1], "toggle") == 0) {
        led_write(led_state ^ 0x1U);
        xil_printf("LED %s\r\n", led_state ? "on" : "off");
    } else {
        led_print_usage();
        return -1;
    }

    return 0;
}

SHELL_EXPORT_CMD(
    SHELL_CMD_PERMISSION(0) |
    SHELL_CMD_TYPE(SHELL_TYPE_CMD_MAIN) |
    SHELL_CMD_DISABLE_RETURN,
    led, led_command, control PL red LED);

int main(void)
{
    if (XGpio_Initialize(&led_gpio, XPAR_AXI_GPIO_LED_DEVICE_ID) != XST_SUCCESS) {
        xil_printf("AXI GPIO initialization failed\r\n");
        return XST_FAILURE;
    }

    XGpio_SetDataDirection(&led_gpio, LED_CHANNEL, 0x0U);
    led_write(0U);

    shell.write = shell_write;
    shell.read = shell_read;

    xil_printf("\r\nZynq AXI-Lite LED Shell\r\n");
    xil_printf("Type \"help\" for commands.\r\n");

    shellInit(&shell, shell_buffer, (unsigned short)sizeof(shell_buffer));

    /* SHELL_TASK_WHILE is enabled, so shellTask() does not return. */
    shellTask(&shell);

    return XST_SUCCESS;
}

