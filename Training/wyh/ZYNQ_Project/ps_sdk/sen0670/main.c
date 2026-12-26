/*
 * SEN0670 (DFRobot Human Pose) gesture sensor on Zynq PS I2C0, polled mode.
 *
 * Platform : Zynq-7000 (EBAZ4205, XC7Z010CLG400-1), Xilinx SDK 2018.3 standalone BSP
 * Wiring   : PS EMIO I2C0 -> sensor C=SCL (P18, DATA3 pin 7),
 *                             D=SDA (M17, DATA3 pin 8), VCC=3.3V (TP1), GND
 * Sensor   : 7-bit address 0x3A, 400 kHz, 3.3V, pull-ups on SCL/SDA
 * Driver   : XIicPs (BSP iicps_v3_8), XPAR_XIICPS_0_DEVICE_ID
 *
 * I2C transport layer (each step is a separate I2C write transaction, optional
 * read transaction, STOP in between, ~2 ms around transactions):
 *   AVAILABLE : W 10 03 00 00 00 00             R 2 bytes, big-endian count
 *   READ n    : W 10 01 n_hi n_lo 00 00          R n bytes (max 50 per chunk)
 *   WRITE p   : W 10 02 n_hi n_lo payload 00 00  (max 50 per chunk)
 * AT commands are written as WRITE payloads, e.g. "AT+INVOKE=1,0,1\r\n".
 *
 * Binary response frame:
 *   [0]0x55 [1]0xAA [2]seq [3]msg_type [4]flags [5][6] [7..8]plen LE
 *   [9..10]crc16 LE  [11..]payload(plen)
 *   total length = 11 + plen; CRC16-CCITT (init 0xFFFF, poly 0x1021) over
 *   bytes [0..8] followed by the payload.
 *   msg_type: 0x00 META, 0x01 BEGIN, 0x03 DET_CHUNK, 0x07 INVOKE_END, 0x11 AT_RSP
 *
 * Written from the DFRobot_HumanPose Arduino driver protocol. Compiles against
 * the generated BSP headers; has not been run on the board yet.
 */

#include "xparameters.h"
#include "xiicps.h"
#include "xil_printf.h"
#include "sleep.h"
#include <string.h>

/* ------------------------------ configuration ------------------------------ */
#define SEN_ADDR              0x3A
#define SEN_SCL_HZ            400000U

#define TR_FEATURE            0x10
#define TR_CMD_READ           0x01
#define TR_CMD_WRITE          0x02
#define TR_CMD_AVAILABLE      0x03
#define TR_MAX_PAYLOAD        50U
#define TR_TXN_DELAY_US       2000U

#define FRM_SOF0              0x55
#define FRM_SOF1              0xAA
#define FRM_HDR_LEN           11U
#define FRM_MSG_META          0x00
#define FRM_MSG_BEGIN         0x01
#define FRM_MSG_DET_CHUNK     0x03
#define FRM_MSG_INVOKE_END    0x07
#define FRM_MSG_AT_RSP        0x11

#define GESTURE_MODEL         4U    /* eGesture */
#define RX_BUF_SIZE           1024U
#define AT_RSP_BUF_SIZE       256U
#define MAX_BOXES             16U
#define INVOKE_POLLS          200U  /* ~15 ms per loop -> ~3 s timeout */
#define INVOKE_POLL_GAP_US    10000U

static const char *const k_gesture_names[] = {
	"zero", "one", "two", "three", "four", "five", "dislike", "like",
	"ok", "stop", "rock", "three2", "two_up", "no_gesture"
};
#define GESTURE_NAME_COUNT \
	(sizeof(k_gesture_names) / sizeof(k_gesture_names[0]))

/* ------------------------------ runtime state ------------------------------ */
typedef struct {
	u16 x;
	u16 y;
	u16 w;
	u16 h;
	u8 score;
	u16 target;
} sen_box_t;

static XIicPs IicPs;

static u8 rx_buf[RX_BUF_SIZE];
static u32 rx_len;

static sen_box_t boxes[MAX_BOXES];
static u16 boxes_total;
static u16 boxes_stored;

static s16 invoke_code;
static volatile int invoke_done;

static u8 at_rsp_buf[AT_RSP_BUF_SIZE];
static u32 at_rsp_len;

/* ------------------------------ small helpers ------------------------------ */
static u16 rd_u16_le(const u8 *p)
{
	return (u16)((u16)p[0] | ((u16)p[1] << 8));
}

static s16 rd_i16_le(const u8 *p)
{
	return (s16)rd_u16_le(p);
}

static u32 rd_u32_le(const u8 *p)
{
	return (u32)p[0] | ((u32)p[1] << 8) |
	       ((u32)p[2] << 16) | ((u32)p[3] << 24);
}

static u16 crc16_ccitt_update(u16 crc, const u8 *data, u32 len)
{
	int i;

	while (len-- > 0U) {
		crc ^= (u16)((u16)(*data++) << 8);
		for (i = 0; i < 8; i++) {
			if ((crc & 0x8000U) != 0U) {
				crc = (u16)((crc << 1) ^ 0x1021U);
			} else {
				crc = (u16)(crc << 1);
			}
		}
	}
	return crc;
}

/* ------------------------------ I2C transport ------------------------------ */
static int bus_wait_idle(void)
{
	int i;

	for (i = 0; i < 1000; i++) {
		if (XIicPs_BusIsBusy(&IicPs) == 0) {
			return 0;
		}
		usleep(100);
	}
	return -1;
}

static int bus_write(const u8 *buf, u32 len)
{
	if (bus_wait_idle() != 0) {
		return -1;
	}
	if (XIicPs_MasterSendPolled(&IicPs, (u8 *)buf, (s32)len,
	                            (u16)SEN_ADDR) != XST_SUCCESS) {
		return -1;
	}
	return 0;
}

static int bus_read(u8 *buf, u32 len)
{
	if (bus_wait_idle() != 0) {
		return -1;
	}
	if (XIicPs_MasterRecvPolled(&IicPs, buf, (s32)len,
	                            (u16)SEN_ADDR) != XST_SUCCESS) {
		return -1;
	}
	return 0;
}

/* 10 02 len_hi len_lo payload(<=50) 00 00, split into chunks of 50 */
static int tr_write(const u8 *data, u32 len)
{
	u8 frame[6 + TR_MAX_PAYLOAD];
	u32 n;

	while (len > 0U) {
		n = (len > TR_MAX_PAYLOAD) ? TR_MAX_PAYLOAD : len;
		frame[0] = TR_FEATURE;
		frame[1] = TR_CMD_WRITE;
		frame[2] = (u8)((n >> 8) & 0xFFU);
		frame[3] = (u8)(n & 0xFFU);
		memcpy(&frame[4], data, n);
		frame[4 + n] = 0x00U;	/* reserved checksum: fixed 0x0000 */
		frame[5 + n] = 0x00U;
		usleep(TR_TXN_DELAY_US);
		if (bus_write(frame, n + 6U) != 0) {
			return -1;
		}
		data += n;
		len -= n;
	}
	return 0;
}

/* write 10 01 len_hi len_lo 00 00 (chunk <= 50), then read the chunk */
static int tr_read(u8 *buf, u32 len)
{
	u8 cmd[6];
	u32 total = 0U;
	u32 n;

	while (total < len) {
		n = len - total;
		if (n > TR_MAX_PAYLOAD) {
			n = TR_MAX_PAYLOAD;
		}
		cmd[0] = TR_FEATURE;
		cmd[1] = TR_CMD_READ;
		cmd[2] = (u8)((n >> 8) & 0xFFU);
		cmd[3] = (u8)(n & 0xFFU);
		cmd[4] = 0x00U;
		cmd[5] = 0x00U;
		usleep(TR_TXN_DELAY_US);
		if (bus_write(cmd, 6U) != 0) {
			/* keep whatever was already read: those bytes are consumed */
			return (total > 0U) ? (int)total : -1;
		}
		usleep(TR_TXN_DELAY_US);
		if (bus_read(buf + total, n) != 0) {
			return (total > 0U) ? (int)total : -1;
		}
		total += n;
	}
	return (int)total;
}

/* write 10 03 00 00 00 00, read 2 bytes big-endian = available byte count */
static int tr_available(void)
{
	u8 cmd[6] = { TR_FEATURE, TR_CMD_AVAILABLE, 0x00U, 0x00U, 0x00U, 0x00U };
	u8 rsp[2] = { 0x00U, 0x00U };

	usleep(TR_TXN_DELAY_US);
	if (bus_write(cmd, 6U) != 0) {
		return -1;
	}
	usleep(TR_TXN_DELAY_US);
	if (bus_read(rsp, 2U) != 0) {
		return -1;
	}
	return ((int)rsp[0] << 8) | (int)rsp[1];
}

static int at_cmd(const char *s)
{
	return tr_write((const u8 *)s, (u32)strlen(s));
}

/* ------------------------------ frame handling ------------------------------ */
static void handle_at_rsp(const u8 *p, u16 plen, u8 flags)
{
	if (at_rsp_len + (u32)plen > AT_RSP_BUF_SIZE) {
		at_rsp_len = 0U;
	}
	if (at_rsp_len + (u32)plen > AT_RSP_BUF_SIZE) {
		return;
	}
	memcpy(at_rsp_buf + at_rsp_len, p, plen);
	at_rsp_len += plen;

	if ((flags & 0x01U) == 0U) {
		return;		/* more chunks follow */
	}

	if (at_rsp_len >= 12U) {
		s8 rsp_type = (s8)at_rsp_buf[1];
		s16 rsp_code = rd_i16_le(at_rsp_buf + 2);
		u16 cmd_id = rd_u16_le(at_rsp_buf + 4);
		u32 data_len = rd_u32_le(at_rsp_buf + 8);

		xil_printf("AT_RSP type=%d code=%d cmd=0x%04x data_len=%u\r\n",
		           (int)rsp_type, (int)rsp_code,
		           (unsigned)cmd_id, (unsigned)data_len);
	} else {
		xil_printf("AT_RSP short (%u bytes)\r\n", (unsigned)at_rsp_len);
	}
	at_rsp_len = 0U;
}

static void reset_boxes(void)
{
	boxes_total = 0U;
	boxes_stored = 0U;
	memset(boxes, 0, sizeof(boxes));
}

static void handle_frame(u8 msg_type, u8 flags, const u8 *p, u16 plen)
{
	u32 i;

	switch (msg_type) {
	case FRM_MSG_AT_RSP:
		handle_at_rsp(p, plen, flags);
		break;

	case FRM_MSG_META:
		if (plen >= 4U) {
			s16 code = rd_i16_le(p);
			u16 model = rd_u16_le(p + 2);

			xil_printf("INVOKE_META code=%d model=%u\r\n",
			           (int)code, (unsigned)model);
		}
		break;

	case FRM_MSG_BEGIN:
		reset_boxes();
		break;

	case FRM_MSG_DET_CHUNK: {
		u16 total;
		u16 offset;
		u8 count;
		u8 item_size;

		if (plen < 6U) {
			break;
		}
		total = rd_u16_le(p + 0);
		offset = rd_u16_le(p + 2);
		count = p[4];
		item_size = p[5];
		if (item_size != 11U) {
			break;
		}
		boxes_total = total;

		for (i = 0; i < (u32)count; i++) {
			const u8 *it = p + 6U + i * 11U;
			u16 idx;

			if (6U + (i + 1U) * 11U > (u32)plen) {
				break;
			}
			idx = (u16)(offset + i);
			if (idx < MAX_BOXES) {
				boxes[idx].x = rd_u16_le(it + 0);
				boxes[idx].y = rd_u16_le(it + 2);
				boxes[idx].w = rd_u16_le(it + 4);
				boxes[idx].h = rd_u16_le(it + 6);
				boxes[idx].score = it[8];
				boxes[idx].target = rd_u16_le(it + 9);
				if ((u16)(idx + 1U) > boxes_stored) {
					boxes_stored = (u16)(idx + 1U);
				}
			}
		}
		break;
	}

	case FRM_MSG_INVOKE_END:
		invoke_code = (plen >= 2U) ? rd_i16_le(p) : (s16)0;
		invoke_done = 1;
		break;

	default:
		break;
	}
}

static void rx_remove(u32 n)
{
	if (n >= rx_len) {
		rx_len = 0U;
		return;
	}
	memmove(rx_buf, rx_buf + n, rx_len - n);
	rx_len -= n;
}

static void process_frames(void)
{
	for (;;) {
		u32 i;
		u32 sof = 0xFFFFFFFFU;
		u32 flen;
		u16 plen;
		u16 crc_rx;
		u16 crc;
		u8 msg_type;
		u8 flags;

		if (rx_len < 2U) {
			break;
		}
		for (i = 0; i + 1U < rx_len; i++) {
			if (rx_buf[i] == FRM_SOF0 && rx_buf[i + 1U] == FRM_SOF1) {
				sof = i;
				break;
			}
		}
		if (sof == 0xFFFFFFFFU) {
			/* no frame start: keep a trailing 0x55, it may be half a SOF */
			if (rx_buf[rx_len - 1U] == FRM_SOF0) {
				rx_buf[0] = FRM_SOF0;
				rx_len = 1U;
			} else {
				rx_len = 0U;
			}
			break;
		}
		if (sof > 0U) {
			rx_remove(sof);
			continue;
		}
		if (rx_len < FRM_HDR_LEN) {
			break;
		}

		plen = rd_u16_le(rx_buf + 7);
		flen = FRM_HDR_LEN + (u32)plen;
		if (flen > RX_BUF_SIZE) {
			rx_remove(1U);	/* bad length field, resync */
			continue;
		}
		if (rx_len < flen) {
			break;
		}

		crc_rx = rd_u16_le(rx_buf + 9);
		crc = crc16_ccitt_update(0xFFFFU, rx_buf, 9U);
		crc = crc16_ccitt_update(crc, rx_buf + FRM_HDR_LEN, plen);
		if (crc != crc_rx) {
			rx_remove(1U);	/* drop one byte and search again */
			continue;
		}

		msg_type = rx_buf[3];
		flags = rx_buf[4];
		handle_frame(msg_type, flags, rx_buf + FRM_HDR_LEN, plen);
		rx_remove(flen);
	}
}

/* one poll: available -> read that many bytes (clamped) -> parse */
static void sensor_pump(void)
{
	int avail;
	u32 want;
	u32 room;
	int got;

	avail = tr_available();
	if (avail <= 0) {
		return;
	}
	room = RX_BUF_SIZE - rx_len;
	if (room == 0U) {
		return;
	}
	want = (u32)avail;
	if (want > room) {
		want = room;
	}
	if (want == 0U) {
		return;
	}
	got = tr_read(rx_buf + rx_len, want);
	if (got > 0) {
		rx_len += (u32)got;
		process_frames();
	}
}

static void sensor_drain(u32 ms)
{
	u32 loops = ms / 10U;

	if (loops == 0U) {
		loops = 1U;
	}
	while (loops-- > 0U) {
		sensor_pump();
		usleep(10000);
	}
}

/* ------------------------------ init and loop ------------------------------ */
static int sensor_init(void)
{
	static const char *const cmds[] = {
		"AT+TPROTO=1\r\n",	/* switch to binary response frames */
		"AT+TPKTSZ=192\r\n",	/* packet size */
		"AT+TKPTS=0\r\n",	/* no keypoints, boxes only */
		"AT+MODEL=4\r\n"	/* gesture model */
	};
	u32 i;

	sleep(1);		/* let the sensor finish power-on */

	for (i = 0; i < (u32)(sizeof(cmds) / sizeof(cmds[0])); i++) {
		if (at_cmd(cmds[i]) != 0) {
			xil_printf("init cmd %u failed\r\n", (unsigned)i);
			return -1;
		}
		sensor_drain(300);
	}
	return 0;
}

static void print_result(void)
{
	u16 i;
	u16 n;

	xil_printf("---- gesture result: code=%d total=%u ----\r\n",
	           (int)invoke_code, (unsigned)boxes_total);

	n = boxes_stored;
	if (n > MAX_BOXES) {
		n = MAX_BOXES;
	}
	if (n == 0U) {
		xil_printf("  (no detection box)\r\n");
		return;
	}
	for (i = 0; i < n; i++) {
		const sen_box_t *b = &boxes[i];
		const char *name = "unknown";

		if ((u32)b->target < (u32)GESTURE_NAME_COUNT) {
			name = k_gesture_names[b->target];
		}
		xil_printf("  [%u] %s (target=%u) score=%u box=(%u,%u,%u,%u)\r\n",
		           (unsigned)i, name, (unsigned)b->target,
		           (unsigned)b->score, (unsigned)b->x, (unsigned)b->y,
		           (unsigned)b->w, (unsigned)b->h);
	}
}

int main(void)
{
	XIicPs_Config *Config;
	s32 Status;
	u32 polls;

	xil_printf("\r\nSEN0670 gesture demo on PS I2C0 (XIicPs polled)\r\n");

	Config = XIicPs_LookupConfig(XPAR_XIICPS_0_DEVICE_ID);
	if (Config == NULL) {
		xil_printf("XIicPs_LookupConfig failed\r\n");
		return XST_FAILURE;
	}

	Status = XIicPs_CfgInitialize(&IicPs, Config, Config->BaseAddress);
	if (Status != XST_SUCCESS) {
		xil_printf("XIicPs_CfgInitialize failed: %d\r\n", (int)Status);
		return XST_FAILURE;
	}

	Status = XIicPs_SetSClk(&IicPs, SEN_SCL_HZ);
	if (Status != XST_SUCCESS) {
		xil_printf("XIicPs_SetSClk(%u) failed: %d\r\n",
		           (unsigned)SEN_SCL_HZ, (int)Status);
		return XST_FAILURE;
	}

	if (sensor_init() != 0) {
		xil_printf("sensor init failed\r\n");
		while (1) {
		}
	}

	xil_printf("sensor ready, start gesture loop\r\n");

	for (;;) {
		invoke_done = 0;
		if (at_cmd("AT+INVOKE=1,0,1\r\n") != 0) {
			xil_printf("AT+INVOKE write failed\r\n");
			usleep(200000);
			continue;
		}

		for (polls = 0; polls < INVOKE_POLLS && !invoke_done; polls++) {
			sensor_pump();
			if (!invoke_done) {
				usleep(INVOKE_POLL_GAP_US);
			}
		}

		if (invoke_done) {
			print_result();
		} else {
			xil_printf("invoke timeout\r\n");
		}
		usleep(20000);
	}

	return 0;
}
