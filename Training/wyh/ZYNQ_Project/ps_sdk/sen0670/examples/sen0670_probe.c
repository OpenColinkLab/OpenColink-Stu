/*
 * PS-side demo 2: minimal SEN0670 "raw probe"
 *   Hardware : EBAZ4205 + same Vivado project, SEN0670 on DATA3 (SCL=P18 SDA=M17)
 *   SDK      : i2c_ps / i2c_ps_bsp, UART J7 @ 115200 8N1
 *
 * Just enough protocol to make the sensor talk, then dump every raw byte it
 * sends (hex). No frame parser, no CRC, no gesture decoding.
 *
 *   WRITE     : W 10 02 len_hi len_lo payload... 00 00   (<=50 bytes each)
 *   READ      : W 10 01 len_hi len_lo 00 00  then  R len bytes (<=50 each)
 *   AVAILABLE : W 10 03 00 00 00 00  then  R 2 bytes (big-endian count)
 * The probe only ever reads up to 50 bytes per poll (one chunk).
 */

#include "xparameters.h"
#include "xiicps.h"
#include "xil_printf.h"
#include "sleep.h"
#include <string.h>

#define SEN_ADDR        0x3A
#define TR_MAX_CHUNK    50U

static XIicPs IicPs;

static int bus_write(const u8 *buf, u32 len)
{
	usleep(2000);
	return (XIicPs_MasterSendPolled(&IicPs, (u8 *)buf, (s32)len,
	                                (u16)SEN_ADDR) == XST_SUCCESS) ? 0 : -1;
}

static int bus_read(u8 *buf, u32 len)
{
	usleep(2000);
	return (XIicPs_MasterRecvPolled(&IicPs, buf, (s32)len,
	                                (u16)SEN_ADDR) == XST_SUCCESS) ? 0 : -1;
}

/* send a string as one transport WRITE: 10 02 00 len payload... 00 00 */
static int tr_write_str(const char *s)
{
	u8 frame[6 + TR_MAX_CHUNK];
	u32 n = (u32)strlen(s);

	if (n > TR_MAX_CHUNK) {
		return -1;
	}
	frame[0] = 0x10U;
	frame[1] = 0x02U;
	frame[2] = 0x00U;
	frame[3] = (u8)n;
	memcpy(&frame[4], s, n);
	frame[4 + n] = 0x00U;
	frame[5 + n] = 0x00U;
	return bus_write(frame, n + 6U);
}

/* bytes waiting in the sensor, or -1 on I2C error */
static int tr_available(void)
{
	u8 cmd[6] = { 0x10U, 0x03U, 0x00U, 0x00U, 0x00U, 0x00U };
	u8 rsp[2] = { 0x00U, 0x00U };

	if (bus_write(cmd, 6U) != 0) {
		return -1;
	}
	if (bus_read(rsp, 2U) != 0) {
		return -1;
	}
	return ((int)rsp[0] << 8) | (int)rsp[1];
}

/* read n (<=50) bytes: W 10 01 00 n 00 00, then R n bytes */
static int tr_read(u8 *out, u32 n)
{
	u8 cmd[6] = { 0x10U, 0x01U, 0x00U, 0x00U, 0x00U, 0x00U };

	if (n > TR_MAX_CHUNK) {
		n = TR_MAX_CHUNK;
	}
	cmd[3] = (u8)n;
	if (bus_write(cmd, 6U) != 0) {
		return -1;
	}
	return bus_read(out, n);
}

int main(void)
{
	static const char *const cmds[] = {
		"AT\r\n",
		"AT+TPROTO=1\r\n",
		"AT+TPKTSZ=192\r\n",
		"AT+TKPTS=0\r\n",
		"AT+MODEL=4\r\n",
		"AT+INVOKE=1,0,1\r\n"
	};
	XIicPs_Config *Config;
	u8 buf[TR_MAX_CHUNK];
	u32 i;
	u32 k;
	u32 n;
	int avail;

	xil_printf("\r\nSEN0670 raw probe on PS I2C0\r\n");

	Config = XIicPs_LookupConfig(XPAR_XIICPS_0_DEVICE_ID);
	if (Config == NULL) {
		xil_printf("XIicPs_LookupConfig failed\r\n");
		return -1;
	}
	if (XIicPs_CfgInitialize(&IicPs, Config, Config->BaseAddress) != XST_SUCCESS) {
		xil_printf("XIicPs_CfgInitialize failed\r\n");
		return -1;
	}
	if (XIicPs_SetSClk(&IicPs, 400000U) != XST_SUCCESS) {
		xil_printf("XIicPs_SetSClk failed\r\n");
		return -1;
	}

	sleep(1);	/* sensor power-on */

	for (i = 0; i < (u32)(sizeof(cmds) / sizeof(cmds[0])); i++) {
		if (tr_write_str(cmds[i]) != 0) {
			xil_printf("write failed at cmd %u\r\n", (unsigned)i);
			for (;;) {
				usleep(1000000);
			}
		}
		usleep(200000);
	}

	xil_printf("dumping raw bytes (stop the run to quit):\r\n");

	for (;;) {
		avail = tr_available();
		if (avail > 0) {
			xil_printf("avail=%d\r\n", avail);
			n = (u32)avail;
			if (n > TR_MAX_CHUNK) {
				n = TR_MAX_CHUNK;
			}
			if (tr_read(buf, n) == 0) {
				for (k = 0; k < n; k++) {
					xil_printf("%02x ", (unsigned)buf[k]);
					if ((k % 16U) == 15U) {
						xil_printf("\r\n");
					}
				}
				xil_printf("\r\n");
			}
		}
		usleep(20000);
	}
	return 0;
}
