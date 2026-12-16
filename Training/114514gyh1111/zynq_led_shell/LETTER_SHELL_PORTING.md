# letter-shell 3.2.4 移植到 Zynq 裸机工程

## 1. 加入源码

将 D 盘 letter-shell 的以下文件加入 SDK 应用工程：

```text
shell.c
shell.h
shell_cfg.h
shell_ext.c
shell_ext.h
shell_cmd_list.c
shell_companion.c
```

本工程放在 `software/letter_shell/`。`shell.c` 会引用 `shell_ext.h`，所以不能只复制 `shell.c` 和 `shell.h`。

在 Xilinx GCC 下，`shell_ext.h` 还需要包含标准定宽大小类型：

```c
#include <stddef.h>
```

## 2. 提供 UART 读写函数

letter-shell 不绑定具体串口驱动，需要给它两个回调：

```c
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
```

本工程由 BSP 将 `inbyte()` / `outbyte()` 映射到 PS UART1，串口参数为 `115200 8N1`。

## 3. 初始化并运行 shell

```c
static Shell shell;
static char shell_buffer[512];

shell.write = shell_write;
shell.read = shell_read;

shellInit(&shell, shell_buffer, (unsigned short)sizeof(shell_buffer));
shellTask(&shell);
```

默认 `SHELL_TASK_WHILE = 1`，因此在裸机下 `shellTask()` 不会返回，可以直接作为 `main()` 的主循环。

## 4. 导出 led 命令

```c
static int led_command(int argc, char *argv[])
{
    /* 解析 on/off/toggle/status，并调用 XGpio_DiscreteWrite() */
    return 0;
}

SHELL_EXPORT_CMD(
    SHELL_CMD_PERMISSION(0) |
    SHELL_CMD_TYPE(SHELL_TYPE_CMD_MAIN) |
    SHELL_CMD_DISABLE_RETURN,
    led, led_command, control PL red LED);
```

letter-shell 自带 `help` 命令。命令通过 GCC section 自动收集，不需要手工维护命令数组。

## 5. 修改链接脚本

必须在 DDR 区域中保留 `shellCommand` 段，否则命令编译成功但运行时找不到：

```ld
.shellCommand :
{
   . = ALIGN(4);
   _shell_command_start = .;
   KEEP (*(shellCommand))
   . = ALIGN(4);
   _shell_command_end = .;
} > ps7_ddr_0
```

本工程的完整修改位于 `software/lscript.ld`。

## 6. 编译和运行

重新导入并编译：

```powershell
& 'D:\Xilinx\SDK\2018.3\bin\xsct.bat' `
  '.\tcl\rebuild_sdk_shell.tcl'
```

成功后可执行文件为：

```text
software_build/zynq_axi_lite_led_app.elf
```

串口命令：

```text
help
help led
led on
led off
led toggle
led status
```

## 常见问题

- `shell_ext.h: No such file or directory`：漏复制 `shell_ext.h`。
- `unknown type name 'size_t'`：在 `shell_ext.h` 中加入 `#include <stddef.h>`。
- `shell.h: No such file or directory`：源文件目录不在 include 路径；可用相对路径 `letter_shell/shell.h`。
- `help` 或 `led` 找不到：检查链接脚本是否保留 `shellCommand` 段。
- 串口有乱码：核对 UART1 MIO24/25、波特率 `115200 8N1` 和终端编码。

