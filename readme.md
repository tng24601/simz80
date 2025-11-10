# What is runz80

runz80 is a Z80 simulator extracted from RunCPM and ported to XCORE. It also has interface to VGA monitor directly with only 1 resistor as additional component.

# A collection of repositories

The project involves several repo from github:

[✔] runz80 for Z80 simulator (from https://github.com/MockbaTheBorg/RunCPM)
[✔] z80mon for monitor program (can't find the source)
[✔] sdcc and sdcc_proj for cross compile c code for bare metal 
[✔] XMOS lib_xud. This is replaced by lib_uart. USB-UART bridge is required instead of running USB CDC class in XCORE.AI.
[✔] lsx.lua. A tool to load binary file to Z80's simulated RAM
[✔] vga output to monitor
[□] bare metal C library
[□] graphics library
[□] BASIC Interpreter 
[□] SD card interface and file system
[✔] tngcrt0.s from sdcc_proj/sdcc_crt/ so that sdcc can be used for development.

# Pins used in XVF3600 EVK

| Port    | Port | Label on EVK  | Decription                          |
|---------|------|---------------|-------------------------------------|
| X0D00   |1A    | SPI_CS_N      | VGA HSYNC                           |
| X0D11   |1D    | SPI_MOSI      | VGA VSYNC                           |
| X0D36   |1M    | MIC_CLK       | VGA GREEN via 200R series resistor  |
| X1D00   |1A    | I2S_DATA0     | TXD                                 |
| X1D01   |1B    | I2S_LRCLK     | RXD                                 |

## UART for Z80

The simulator offers a 64KB RAM and a UART. The UART has only 2 registers:

```c
#define UART_CSR        0x80         // Control and Status Register
#define UART_CSR_TXE    0b00000001   // 0: TX FIFO is busy. 1: TX FIFO is empty
#define UART_CSR_RXR    0b00010000   // 0: no char in RX FIFO. 1: char ready in RX FIFO
#define UART_DR         0x81         // DATA register
```

It makes the Z80 UART as a serial terminal interface to outside world.

## VGA signal generation

Characters sent from Z80 code via Z80 UART will be rendered into Video RAM. Video RAM is not directly available to Z80 domain. It is the XCORE do the rendering and also generate the VGA signals using it's GPIO pins.

The VGA generates 640x480x60Hz. Pixel clock is 25.175MHz. This requires XU316 system clock to be 503.5MHz and reference clock to 100.7MHz.

For 8x16 characters, a horizontal line of 640 visible pixels gives 80 columns and 480 lines gives 30 character rows. 640x480x1bpp requires 38.4KB of VRAM. 640 visible pixels per line requires 20 32-bit WORD to be shifted. Sync pulse, front and back porch is generated via firmware and doens't occupy extra RAM.

```c
// scan 1 line
for (scanline = 0; scanline < VRES; scanline++) {
    for (pwi=0; pwi < FULL_LINE_PWI; pwi++) {
        p_green <: VRAM[scanline][pwi] @ pix_port_count;
        pix_port_count += 32;
    }
}

```

The character font is 7x10 resolution with a character of 8x16 pixels.

# Debug monitor

The debug monitor was downloaded from internet. However, I have problem locating where did I download it. It is pretty much un-touched. Please let me know if anyone knows where is it from.

# Download Z80 binary

2 approaches were considered for download.

1. The host app sends the firmware from PC, XU316 do the reception and handshakes and put the raw data to the Z80 RAM memory variable. This provide very fast download.

2. The XU316 works as a transparent UART FIFO. All the protocol and handshakes are done by simulated Z80 code. This will slow the process.

Both methods are implemented but only the first method is released. The release uses a XMODEM handshakes but no CRC check.

# Memory map

```
      +------------------+
FFFF  | Z80mon variables |
      |                  |
      +------------------+
FEFC  | STACK            |
      |                  |
      +------------------+
      |                  |
EE00  | out (#ff),A inst |  This to trigger fast download
      +------------------+
E51B  |                  |
      | Z80mon code      |  Z80mon from internet
      |                  |
E000  |                  |
      +------------------+
7FFF  |                  |
      |                  |
      | FREE             |
      |                  |
      |                  |
      |                  |
0000  |                  |
      +------------------+

```

# Test Procedure

1. cd to runz80/sw_runz80/app_runz80, cp .../xmodem/xmodem.bin ./src
2. xmake clean && xmake && xrun --xscope bin/app_blank.xe
3. cd to sdcc_proj/test1,
4. minicom -b 115200 -D/dev/ttyUSB0
5. set address to 0xEE00 by typing EE00<ENTER>
6. X<ENTER> to execute code at 0xEE00 (i.e. trigger XCORE to start fast download)
7. CTRL-A CTRL-X to quit minicom
8. lua lsx.lua testsim.bin and wait till it is done.
9. minicom -b 115200 -D/dev/ttyUSB0 to get back to terminal mode
10. 0<ENTER>. Then X</ENTER> to execute testsim.bin code loaded to 0x0000

