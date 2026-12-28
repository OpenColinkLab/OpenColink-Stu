#include <stddef.h>
#include <string.h>
#include "xparameters.h"
#include "xstatus.h"
#include "xuartps.h"
#include "xil_printf.h"
#include "xgpio.h"
#include "shell.h"

#define CP5_STAGE       3     
#define UART_DEVICE_ID  XPAR_PS7_UART_1_DEVICE_ID
#define UART_BAUD       115200U
#define LED_DEVICE_ID   XPAR_AXI_GPIO_0_DEVICE_ID
#define LED_CHANNEL     1U
#define LED_ON          0U    
#define LED_OFF         1U

#if CP5_STAGE < 1 || CP5_STAGE > 3
#error "CP5_STAGE must be 1, 2 or 3"
#endif

static XUartPs uart;

/* 仅用于 U-Boot 已经正常收发串口的测试环境。
 * 保留 U-Boot 设置的时钟和波特率，避免根据另一套时钟配置重算分频值。
 * 这里只记录 UART1 配置信息，供下面的寄存器级收发函数读取基地址。
 * 未初始化完整的 XUartPs 实例，不要将它交给需要 IsReady 的高级驱动接口。
 */
static int uart_init(XUartPs *device)
{
    XUartPs_Config *config = XUartPs_LookupConfig(UART_DEVICE_ID);
    if (config == NULL) {
        return XST_FAILURE;
    }

    device->Config = *config;
    return XST_SUCCESS;
}

/* 非阻塞接收 */
static signed short uart_read(char *data, unsigned short len)
{
    u32 base = uart.Config.BaseAddress;

    if (data == NULL || len == 0U) {
        return 0;
    }

    if (!XUartPs_IsReceiveData(base)) {
        return 0;
    }

    data[0] = (char)XUartPs_RecvByte(base);
    return 1; 
}


static signed short uart_write(char *data, unsigned short len)
{
    unsigned short i;

    if (data == NULL || len == 0U) {
        return 0;
    }

    for (i = 0; i < len; ++i) {
        XUartPs_SendByte(uart.Config.BaseAddress, (u8)data[i]);
    }
    return (signed short)len;
}

#if CP5_STAGE >= 2
static Shell shell;
static char shell_buffer[1024];  

/* 串口读写 Shell */
static void shell_init(void)
{
    shell.read = uart_read;
    shell.write = uart_write;
    shellInit(&shell, shell_buffer, sizeof(shell_buffer));
}
#endif

#if CP5_STAGE == 3
static XGpio led_gpio;

/* 初始化AXI GPIO */
static int led_init(XGpio *gpio)
{
    if (XGpio_Initialize(gpio, LED_DEVICE_ID) != XST_SUCCESS) {
        return XST_FAILURE;
    }

    XGpio_SetDataDirection(gpio, LED_CHANNEL, 0U);
    XGpio_DiscreteWrite(gpio, LED_CHANNEL, LED_OFF);
    return XST_SUCCESS;
}

static int led_cmd(int argc, char *argv[])
{
    if (argc == 2 && strcmp(argv[1], "on") == 0) {
        XGpio_DiscreteWrite(&led_gpio, LED_CHANNEL, LED_ON);
        shellWriteString(&shell, "LED ON\r\n");
    } else if (argc == 2 && strcmp(argv[1], "off") == 0) {
        XGpio_DiscreteWrite(&led_gpio, LED_CHANNEL, LED_OFF);
        shellWriteString(&shell, "LED OFF\r\n");
    } else {
        shellWriteString(&shell, "Usage: led on | led off\r\n");
        return -1;
    }
    return 0;
}

SHELL_EXPORT_CMD(
    SHELL_CMD_PERMISSION(0) | SHELL_CMD_TYPE(SHELL_TYPE_CMD_MAIN) |
    SHELL_CMD_DISABLE_RETURN,
    led, led_cmd, led on | led off
);
#endif

int main(void)
{
    if (uart_init(&uart) != XST_SUCCESS) {
        return XST_FAILURE;
    }
    xil_printf("\r\nCP5 UART1 (U-Boot settings)\r\n");

#if CP5_STAGE == 1
    char banner[] = "Echo test: type abc\r\n";
    char ch;
    uart_write(banner, (unsigned short)(sizeof(banner) - 1U));
    for (;;) {
        if (uart_read(&ch, 1U) == 1) {
            uart_write(&ch, 1U);
        }
    }
#else
#if CP5_STAGE == 3
    xil_printf("Initializing AXI GPIO...\r\n");
    if (led_init(&led_gpio) != XST_SUCCESS) {
        xil_printf("GPIO init failed\r\n");
        return XST_FAILURE;
    }
#endif

    shell_init();
    for (;;) {
        shellTask(&shell);
    }
#endif
}
