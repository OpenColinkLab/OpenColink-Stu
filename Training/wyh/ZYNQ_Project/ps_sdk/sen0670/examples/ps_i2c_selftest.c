/*
 * PS-side demo 4: PS I2C0 controller register check (no external device)
 *   Hardware : EBAZ4205 + same Vivado project (only the PS side is used)
 *   SDK      : i2c_ps / i2c_ps_bsp, UART J7 @ 115200 8N1
 *
 * Initializes the PS I2C0 hard core through the BSP driver at 400 kHz, then
 * prints a few controller registers straight from its base address.
 * Handy to prove that the PS<->I2C0 mapping (0xE0004000) works even with
 * nothing wired to the SCL/SDA pins.
 *
 *   CR  (0x00) control register   - run/enable/master bits
 *   SR  (0x04) status register    - BUS_BUSY bit tells if SDA/SCL are stuck low
 *   ISR (0x10) interrupt status   - latched flags from earlier transfers
 */

#include "xparameters.h"
#include "xiicps.h"
#include "xil_printf.h"
#include "sleep.h"

static XIicPs IicPs;

int main(void)
{
	XIicPs_Config *Config;
	u32 base;

	xil_printf("\r\nPS I2C0 controller register check\r\n");

	Config = XIicPs_LookupConfig(XPAR_XIICPS_0_DEVICE_ID);
	if (Config == NULL) {
		xil_printf("XIicPs_LookupConfig failed\r\n");
		return -1;
	}
	base = Config->BaseAddress;
	xil_printf("device id = %d, base = 0x%08x\r\n",
	           (int)XPAR_XIICPS_0_DEVICE_ID, (unsigned)base);

	if (XIicPs_CfgInitialize(&IicPs, Config, base) != XST_SUCCESS) {
		xil_printf("XIicPs_CfgInitialize failed\r\n");
		return -1;
	}
	if (XIicPs_SetSClk(&IicPs, 400000U) != XST_SUCCESS) {
		xil_printf("XIicPs_SetSClk failed\r\n");
		return -1;
	}

	xil_printf("input clock = %u Hz, bus clock = 400000 Hz\r\n",
	           (unsigned)Config->InputClockHz);
	xil_printf("CR  = 0x%08x\r\n", (unsigned)XIicPs_ReadReg(base, XIICPS_CR_OFFSET));
	xil_printf("SR  = 0x%08x\r\n", (unsigned)XIicPs_ReadReg(base, XIICPS_SR_OFFSET));
	xil_printf("ISR = 0x%08x\r\n", (unsigned)XIicPs_ReadReg(base, XIICPS_ISR_OFFSET));
	xil_printf("bus busy = %d\r\n", (int)XIicPs_BusIsBusy(&IicPs));

	for (;;) {
		usleep(1000000);
	}
	return 0;
}
