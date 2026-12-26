/*
 * PS-side demo 1: I2C bus scanner on Zynq PS I2C0
 *   Hardware : EBAZ4205 + same Vivado project (ps7_i2c_0 via EMIO, SCL=P18 SDA=M17)
 *   SDK      : i2c_ps / i2c_ps_bsp, UART J7 @ 115200 8N1
 *
 * Probes every 7-bit address 0x08..0x77 with a 1-byte write.
 *   XST_SUCCESS  -> a slave ACKed the address
 *   XST_FAILURE  -> nobody answered (NACK)
 * With the SEN0670 on the bus you should see:  found device at 0x3a
 */

#include "xparameters.h"
#include "xiicps.h"
#include "xil_printf.h"
#include "sleep.h"

static XIicPs IicPs;

int main(void)
{
	XIicPs_Config *Config;
	u8 dummy = 0x00U;
	u16 addr;
	int found = 0;

	xil_printf("\r\nI2C scanner on PS I2C0 (400 kHz)\r\n");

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

	for (addr = 0x08U; addr <= 0x77U; addr++) {
		usleep(1000);	/* small gap between probes */
		if (XIicPs_MasterSendPolled(&IicPs, &dummy, 1, addr) == XST_SUCCESS) {
			xil_printf("  found device at 0x%02x\r\n", (unsigned)addr);
			found++;
		}
	}

	xil_printf("scan done: %d device(s) found\r\n", found);

	for (;;) {
		usleep(1000000);
	}
	return 0;
}
