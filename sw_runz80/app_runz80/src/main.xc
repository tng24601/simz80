#include <xs1.h>
#include <platform.h>
#include <stdio.h>
#include <stdlib.h>
#include <xccompat.h>

#include <uart.h>

port p_uart_rx = on tile[1] : XS1_PORT_1B;    //X0D01 LRCK pin
port p_uart_tx = on tile[1] : XS1_PORT_1C;   //X0D10 BCLK pin 

extern "C" {
    void cpu_task(void);
    void put_uartrx_buf(char c);
    char get_uarttx_buf(void);
    int  uarttx_buf_empty(void);
    void uart_buf_init(void);
};

// in vga.xc
extern void app_tsk(chanend cc_vga);
extern void video_scan_task(void);

#define BAUD_RATE       115200 
#define RX_BUFFER_SIZE  512       // change from 64 to 512 for xmodem

void fifo(client uart_tx_if i_uart_tx, client uart_rx_if i_uart_rx, chanend cc_vga)
{
    uint8_t rx_data;
    uint8_t tx_data;

    uart_buf_init();
    printf("UART FIFO started\n");
    par {
        {
            while (1) {    //whatever received from PC, send to Z80
                rx_data = i_uart_rx.wait_for_data_and_read();
                put_uartrx_buf(rx_data);  //Z80's RX not PC's
            }
        }

        {
            while (1) {   //whatever received from Z80, send to PC and send to VGA
               if (!uarttx_buf_empty()) {         //flush Z80's Tx buffer
                   char ch = get_uarttx_buf();
                   i_uart_tx.write(ch);
                   cc_vga <: (0xF2000000 | ch);  //send to VGA
               }
            }
        }
    }
}

int main()
{
    interface uart_rx_if i_rx;
    interface uart_tx_if i_tx;
    input_gpio_if i_gpio_rx;
    output_gpio_if i_gpio_tx[1];

    chan c_vga;

    par
    {
        on tile[0]: video_scan_task();
        on tile[0]: app_tsk(c_vga);

        on tile[1]: cpu_task();
        on tile[1]: output_gpio(i_gpio_tx, 1, p_uart_tx, null);
        on tile[1]: uart_tx(i_tx, null,
                            BAUD_RATE, UART_PARITY_NONE, 8, 1,
                            i_gpio_tx[0]);
        on tile[1].core[0] : input_gpio_1bit_with_events(i_gpio_rx, p_uart_rx);
        on tile[1].core[0] : uart_rx(i_rx, null, RX_BUFFER_SIZE,
                                     BAUD_RATE, UART_PARITY_NONE, 8, 1,
                                     i_gpio_rx);
        on tile[1]: fifo(i_tx, i_rx, c_vga);
    }
    return 0;
}



