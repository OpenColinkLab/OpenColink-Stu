/*
 * main.c
 *
 *  Created on: 2026Äê12ÔÂ23ÈÕ
 *      Author: WenYH
 */
#include "xparameters.h"
#include "xiicps.h"
#include "xil_printf.h"
#include "sleep.h"

#define EEPROM_ADDR     0x50U
#define TEST_ADDR       0x00U

static XIicPs IicPs;

int main(void)
{
	XIicPs_Config *Config;
	u8 wbuf[2];
	u8 addr = TEST_ADDR;
	u8 wval = 0xA5U;
	u8 rval = 0x00U;

	xil_printf("\r\nAT24C02 EEPROM demo on PS I2C0\r\n");

	Config = XIicPs_LookupConfig(XPAR_XIICPS_0_DEVICE_ID);
	if (Config == NULL) {
		xil_printf("XIicPs_LookupConfig failed\r\n");
		return -1;
	}
	if (XIicPs_CfgInitialize(&IicPs, Config, Config->BaseAddress) != XST_SUCCESS) {
		xil_printf("XIicPs_CfgInitialize failed\r\n");
		return -1;
	}
	if (XIicPs_SetSClk(&IicPs, 100000U) != XST_SUCCESS) {
		xil_printf("XIicPs_SetSClk failed\r\n");
		return -1;
	}

	/* 1. write: memory address + data */
	wbuf[0] = TEST_ADDR;
	wbuf[1] = wval;
	if (XIicPs_MasterSendPolled(&IicPs, wbuf, 2, EEPROM_ADDR) != XST_SUCCESS) {
		xil_printf("EEPROM write failed (module on 0x50?)\r\n");
		for (;;) {
			usleep(1000000);
		}
	}
	usleep(10000);		/* wait for the internal write cycle */

	/* 2. read: set memory address, then read one data byte */
	if (XIicPs_MasterSendPolled(&IicPs, &addr, 1, EEPROM_ADDR) != XST_SUCCESS) {
		xil_printf("EEPROM address set failed\r\n");
		return -1;
	}
	usleep(1000);
	if (XIicPs_MasterRecvPolled(&IicPs, &rval, 1, EEPROM_ADDR) != XST_SUCCESS) {
		xil_printf("EEPROM read failed\r\n");
		return -1;
	}

	xil_printf("wrote 0x%02x at 0x%02x, read back 0x%02x -> %s\r\n",
	           (unsigned)wval, (unsigned)TEST_ADDR, (unsigned)rval,
	           (rval == wval) ? "OK" : "MISMATCH");

	for (;;) {
		usleep(1000000);
	}
	return 0;
}

