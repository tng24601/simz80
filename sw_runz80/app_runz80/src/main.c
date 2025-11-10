#include <xs1.h>
#include <platform.h>
#include <timer.h>

#include "globals.h"
#include "abstraction_posix.h"

#include "ram.h"		// ram.h - Implements the RAM
//#include "console.h"	// console.h - Defines all the console abstraction functions
#include "cpu.h"		// cpu.h - Implements the emulated CPU

#include "z80mon.h"     //monitor code
//#include "rom.h"        // MSFT BASIC
//#include "xmodem.h"     // Z80 based xMODEM

//hardcoded defines
#define DSKByte         0x04
#define START_ADDR      0xE000     //place holder
#define CCPaddr         START_ADDR

//XMODEM related
#define MAX_ERR  100
#define MAX_RETRY 50

#define XMODEM_SOH 0x01
#define XMODEM_STX 0x02
#define XMODEM_EOT 0x04
#define XMODEM_ACK 0x06
#define XMODEM_NAK 0x15
#define XMODEM_CAN 0x18
#define XMODEM_CRC_CHR 'C'

#define XMODEM_DATA_SIZE_SOH 128  /* for Xmodem protocol */
#define XMODEM_DATA_SIZE_STX 1024 /* for 1K xmodem protocol */

#define XMODEM_DATA_SIZE  XMODEM_DATA_SIZE_SOH
#define XMODEM_HEAD   XMODEM_SOH

#define XMODEM_PKT_SIZE (XMODEM_DATA_SIZE + 5)

uint8_t pkt_head;
uint8_t pkt_id;
uint8_t pkt_uid;
uint8_t pkt_data[XMODEM_DATA_SIZE];
uint8_t pkt_crc_hi;
uint8_t pkt_crc_lo;


// uart buf related
#define UART_BUF_SIZE             512         // change from 64 to 512 for xmodem
#define UART_BUF_SIZE_MSK         (UART_BUF_SIZE-1)
char uartrx_buf[UART_BUF_SIZE];
char uarttx_buf[UART_BUF_SIZE];

typedef struct {
    char *buf;
    int empty_idx;
    int next_data_idx; 
    int full;
    int empty;
} uart_t; 

volatile uart_t uartrx;
volatile uart_t uarttx;

void uart_buf_init(void) {
    uartrx.buf = uartrx_buf;
    uartrx.empty_idx = 0;      //when 2 idx are equal. It could be full or empty. Need additional flags.
    uartrx.next_data_idx = 0;
    uartrx.full = 0;
    uartrx.empty = 1;

    uarttx.buf = uarttx_buf;
    uarttx.empty_idx = 0;      //when 2 idx are equal. It could be full or empty. Need additional flags.
    uarttx.next_data_idx = 0;
    uarttx.full = 0;
    uarttx.empty = 1;
}

void put_uart_buf(uart_t *u, char c) {
    if (u->full) {
        return;
    } else {
        u->empty = 0;   //put a char. Can't be empty.
        u->buf[u->empty_idx] = c;
        u->empty_idx = (u->empty_idx + 1) & UART_BUF_SIZE_MSK;
        if (u->empty_idx == u->next_data_idx) {  //full
            u->full = 1;
        }
        return;
    }
}

char get_uart_buf(uart_t *u) {
    char res;

    if (u->empty) {   //empty
        return 0xff;
    } else {
        res = u->buf[u->next_data_idx];
        u->full = 0;  //read a data. Can't be full now.
        u->next_data_idx = (u->next_data_idx+1) & UART_BUF_SIZE_MSK;
        if (u->empty_idx == u->next_data_idx) {   //empty
            u->empty = 1;
        }
        return (res);
    }
}

int uart_buf_empty(uart_t *u) {
    return (u->empty);
}

int uart_buf_full(uart_t *u) {
    return (u->full);
}

char get_uartrx_buf(void) {
    return (get_uart_buf(&uartrx));
}

char wait_uartrx_char(void) {          // wait and read a char from UART RX buffer
    while (uart_buf_empty(&uartrx)) {
        delay_microseconds(100);
    };   // blocking
    return (get_uart_buf(&uartrx));
}
char get_uarttx_buf(void) {
    return (get_uart_buf(&uarttx));
}

void put_uartrx_buf(char c) {
    put_uart_buf(&uartrx, c);
}

//Z80 OUT (TXPORT),A or so. Put the data into uarttx buffer.
void put_uarttx_buf(char c) {
    put_uart_buf(&uarttx, c);
}

int uartrx_buf_empty(void) {
    return(uart_buf_empty(&uartrx));
}

int uarttx_buf_empty(void) {
    return(uart_buf_empty(&uarttx));
}

int uartrx_buf_full(void) {
    return(uart_buf_full(&uartrx));
}

int uarttx_buf_full(void) {
    return(uart_buf_full(&uarttx));
}

//-------------------------------------------------------
//--- XMODEM --------------------------------------------
//-------------------------------------------------------

// return crc16 value
static uint16_t crc16(const uint8_t *buf, int sz) {
	uint16_t crc = 0;
	while (--sz >= 0) {
		int i;
		crc = crc ^ ((uint16_t) *buf++) << 8;
		for (i = 0; i < 8; i++) {
			if (crc & 0x8000) {
				crc = crc << 1 ^ 0x1021;
			} else {
				crc <<= 1;
			}
		}
	}
	return crc;
}

// start to receive a file
// @return: 0 on success, -1 on error
void recv_start(void) {
    uint16_t memaddr = 0;        // load the binary starts from address 0x0000
	while (1) {
		/* receive one packet */
        pkt_head = wait_uartrx_char();
        switch(pkt_head) {
            case XMODEM_HEAD:
                 // start new frame
                 printf("new frame\n");
                 break;                 
            case XMODEM_EOT:
                 // finished ok
                 put_uarttx_buf(XMODEM_ACK);
                 printf("Bye\n");
                 return;
            default:
                 // error, cancel it
                 put_uarttx_buf(XMODEM_CAN);
                 return;
        }
        pkt_id = wait_uartrx_char();
        pkt_uid = wait_uartrx_char();
        for (int i=0; i<XMODEM_DATA_SIZE_SOH; i++) {
            pkt_data[i] = wait_uartrx_char();
            delay_microseconds(10);            // BUG:
        }
        printf("read crc bytes\n");
        pkt_crc_hi = wait_uartrx_char();
        pkt_crc_lo = wait_uartrx_char();

        // debug
        printf("id, uid = %d %d\n", pkt_id, pkt_uid);
        for (int i=0; i<(XMODEM_DATA_SIZE_SOH/8); i++) {
            for (int j=0; j<8; j++) {
                printf("%02X ", pkt_data[i*8+j]);
            }
            printf("\n");
        }
        printf("crc rx = %02X %02X\n", pkt_crc_hi, pkt_crc_lo);

        uint16_t crc_caled = crc16(pkt_data, XMODEM_DATA_SIZE_SOH);
        printf("crc caled = %02X %02X\n", crc_caled >> 8, crc_caled & 0xFF);
        if (crc_caled != ((uint16_t) pkt_crc_hi << 8) + pkt_crc_lo) {
            // error, cancel it
            put_uarttx_buf(XMODEM_CAN);
            printf("crc error\n");
            return;
        };
        printf("copy data ... \n");
        // crc is good. Copy data to RAM
        for (int idx=0; idx<XMODEM_DATA_SIZE_SOH ; idx++) {
            _RamWrite(memaddr++, pkt_data[idx]);
        }
    }
    // should never come to here.
    return;
}

void xcore_xmodem(void) {
    uint8_t ch;

    for (int pk=0; pk<512; pk++) {     // 512 packet = 64KB
        // loop back test
        ch = wait_uartrx_char();
        if (ch == XMODEM_SOH) {
            for (int idx=0; idx < 128; idx++) {
                // put_uarttx_buf(ch);
                ch = wait_uartrx_char();
                _RamWrite(pk*128+idx, ch);
            }
            put_uarttx_buf(XMODEM_ACK);
        } else if (ch == XMODEM_EOT) {
            put_uarttx_buf(XMODEM_ACK);
            return;
        } else {
            put_uarttx_buf(XMODEM_NAK);
            _RamWrite(0xd100, 0xee);    // BUG:
            _RamWrite(0xd101, ch);
            return;
        }

        // for (int trial = 0; trial < MAX_ERR; trial++) {
        //     put_uarttx_buf('C');
        //     if (uart_buf_empty(&uartrx) == 0) {
        //         // received something starts XMODEM
        //         recv_start();
        //         break;
        //     }
        //     delay_milliseconds(400);
        // }
    }
    return;
}

//-------------------------------------------------
const unsigned char XMODEM[] = { 0xD3, 0xFF, 0xC3, 0x00, 0xE0 };
void preload_ram(void) {
    // preload data to ram for excution
    for (int i=0; i<1308; i++) {
        _RamWrite(0xE000+i, Z80MON[i]);
    }

    // preload out (#FF), A to 0xD000
    for (int i=0; i<5 ; i++) {
        _RamWrite(0xEE00+i, XMODEM[i]);
    }
}

void cpu_task(void) {

	_host_init();
	//_console_init();
	_puts("Z80 Simulator\n");
    preload_ram();

	while (TRUE) {
		_puts(CCPHEAD);
		//_PatchCPM();		// Patches the CP/M entry points and other things in
		Status = 0;

		//_RamLoad((uint8_t *)CCPname, CCPaddr);	// Loads the CCP binary file into memory
		Z80reset();			// Resets the Z80 CPU
		SET_LOW_REGISTER(BC, _RamRead(DSKByte));	// Sets C to the current drive/user
		PC = CCPaddr;		// Sets CP/M application jump point
		Z80run();			// Starts simulation

		if (Status == 1)	// This is set by a call to BIOS 0 - ends CP/M
			break;
	}

	_console_reset();
	_puts("\r\n");
}

