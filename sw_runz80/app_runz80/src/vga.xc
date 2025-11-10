// Re-inventing the Wheel
// VGA output timing generation (c) 2018 
// Update:

#include <xs1.h>
#include <platform.h>
#include <xclib.h>
#include <stdio.h>
#include <stdint.h>
#include <debug_print.h>
#include <timer.h>
#include "./font7x20.h"
#include "./logo.h"

#define FB_HRES			    640
#define FB_VRES				480
#define FB_PIXEL_PER_WORD_SHFT 0
#define FB_PIXEL_PER_WORD	(32)
#define FB_BPP              (32/FB_PIXEL_PER_WORD)
#define FB_WORD_PER_LINE    (FB_HRES/FB_PIXEL_PER_WORD)
#define VDO_PX_CLOCK		25175000 //need 100.7MHz referene clock
#define VDO_LINE_PER_FRAME  525
#define VDO_PX_PER_LINE		800
#define VDO_HS_FRONT_P		16      //pixel
#define VDO_HS_SYNC			96      //(16+96+48)+640 = 800
#define VDO_HS_BACK_P		48      //(16+96+48)=160 / 25.18M = 20.8us
// #define VDO_H_LINE_PX       (VDO_HS_FRONT_P+VDO_HS_SYNC+VDO_HS_BACK_P+FB_HRES)
#define VDO_VS_FRONT_P		10		//lines
#define VDO_VS_SYNC			2		//(10+2+33)+480 = 525
#define VDO_VS_BACK_P		33
#define IS_VSYNC			0xC0	//vflyback sync flag
#define FONT_HEIGHT         16
#define FONT_WIDTH          8

#define gen_hsync		po_video @ px_count <: 0; \
                        px_count += VDO_HS_FRONT_P; \
                        po_hsync @ px_count <: 0; \
                        px_count += VDO_HS_SYNC; \
                        po_hsync @ px_count <: 1; \
                        px_count += VDO_HS_BACK_P
                        // TODO: the last is redundant ?

// TODO: Need to update the correct port
on tile[0] : out buffered port:32  po_video = XS1_PORT_1M;  //X0D36 MIC_CLK (1.8V)
on tile[0] : out port po_vsync = XS1_PORT_1D;  //X0D11 PI_SPI_MOSI (3.3V)
on tile[0] : out buffered port:1  po_hsync = XS1_PORT_1A;  //X0D00 PI_SPI_CS_N (3.3V)

on tile[0]: clock blk_clk = XS1_CLKBLK_1;	//100.7MHz

uint32_t framebuf[FB_HRES * FB_VRES / FB_PIXEL_PER_WORD];  //global frame buffer
uint32_t fb_char_row = 0;
uint32_t fb_char_col = 0;
char strbuf[160];         //global string buffer

//scroll vRAM by n scan lines
void fb_scroll_line(unsigned int * unsafe p_fb, uint32_t n) {
    uint32_t ln;
    for (ln = 0; ln < FB_VRES - n; ln++) {
        unsafe {
            //copy 1 scan line (20 WORDS)
            *(p_fb + ln*FB_WORD_PER_LINE +  0) = *(p_fb + (ln+n)*FB_WORD_PER_LINE +  0);
            *(p_fb + ln*FB_WORD_PER_LINE +  1) = *(p_fb + (ln+n)*FB_WORD_PER_LINE +  1);
            *(p_fb + ln*FB_WORD_PER_LINE +  2) = *(p_fb + (ln+n)*FB_WORD_PER_LINE +  2);
            *(p_fb + ln*FB_WORD_PER_LINE +  3) = *(p_fb + (ln+n)*FB_WORD_PER_LINE +  3);
            *(p_fb + ln*FB_WORD_PER_LINE +  4) = *(p_fb + (ln+n)*FB_WORD_PER_LINE +  4);
            *(p_fb + ln*FB_WORD_PER_LINE +  5) = *(p_fb + (ln+n)*FB_WORD_PER_LINE +  5);
            *(p_fb + ln*FB_WORD_PER_LINE +  6) = *(p_fb + (ln+n)*FB_WORD_PER_LINE +  6);
            *(p_fb + ln*FB_WORD_PER_LINE +  7) = *(p_fb + (ln+n)*FB_WORD_PER_LINE +  7);
            *(p_fb + ln*FB_WORD_PER_LINE +  8) = *(p_fb + (ln+n)*FB_WORD_PER_LINE +  8);
            *(p_fb + ln*FB_WORD_PER_LINE +  9) = *(p_fb + (ln+n)*FB_WORD_PER_LINE +  9);
            *(p_fb + ln*FB_WORD_PER_LINE + 10) = *(p_fb + (ln+n)*FB_WORD_PER_LINE + 10);
            *(p_fb + ln*FB_WORD_PER_LINE + 11) = *(p_fb + (ln+n)*FB_WORD_PER_LINE + 11);
            *(p_fb + ln*FB_WORD_PER_LINE + 12) = *(p_fb + (ln+n)*FB_WORD_PER_LINE + 12);
            *(p_fb + ln*FB_WORD_PER_LINE + 13) = *(p_fb + (ln+n)*FB_WORD_PER_LINE + 13);
            *(p_fb + ln*FB_WORD_PER_LINE + 14) = *(p_fb + (ln+n)*FB_WORD_PER_LINE + 14);
            *(p_fb + ln*FB_WORD_PER_LINE + 15) = *(p_fb + (ln+n)*FB_WORD_PER_LINE + 15);
            *(p_fb + ln*FB_WORD_PER_LINE + 16) = *(p_fb + (ln+n)*FB_WORD_PER_LINE + 16);
            *(p_fb + ln*FB_WORD_PER_LINE + 17) = *(p_fb + (ln+n)*FB_WORD_PER_LINE + 17);
            *(p_fb + ln*FB_WORD_PER_LINE + 18) = *(p_fb + (ln+n)*FB_WORD_PER_LINE + 18);
            *(p_fb + ln*FB_WORD_PER_LINE + 19) = *(p_fb + (ln+n)*FB_WORD_PER_LINE + 19);
        }
    }
    for (ln = FB_VRES - n; ln < FB_VRES; ln++) {
        unsafe {
            // clear a scan line
            *(p_fb + ln*FB_WORD_PER_LINE + 0) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 1) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 2) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 3) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 4) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 5) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 6) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 7) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 8) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 9) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 10) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 11) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 12) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 13) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 14) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 15) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 16) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 17) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 18) = 0;
            *(p_fb + ln*FB_WORD_PER_LINE + 19) = 0;
        }
    }
}

// TODO: test
void fb_clrscr(uint32_t * unsafe fb) {
    for (int i=0; i<(FB_HRES*FB_VRES)/FB_PIXEL_PER_WORD-1; i++) {
        unsafe {
            *(fb + i) = 0;
        }
    }
}

//only work for 1-bit per pixel
void fb_pix_xy(uint32_t * unsafe fb, uint32_t x, uint32_t line, uint32_t v)
{
     uint32_t value;
     uint32_t offset_w;
     uint32_t mask;
     uint32_t vv;

     vv = (v != 0) ? 1 : 0;
     mask = 1 << (FB_PIXEL_PER_WORD - (x % FB_PIXEL_PER_WORD) -1 );
     offset_w = (line*FB_HRES/FB_PIXEL_PER_WORD)+(x/FB_PIXEL_PER_WORD);
     unsafe {
        value  = *(fb + offset_w) & ~mask;
        value  |= (vv << (FB_PIXEL_PER_WORD - (x % FB_PIXEL_PER_WORD) -1 ));
        *(fb + offset_w) = value;
     }
     //debug_printf("%d, %d = %d, %08X\n", line, x, offset, mask);
     //debug_printf("pw = %X. add = %X, val = %X\n", pw, pw+offset, value);
}

void fb_hline(uint32_t * unsafe fb, uint32_t x1, uint32_t x2, uint32_t line, uint32_t v) {
    uint32_t i;
    for (i = x1; i <=x2; i++) {
        fb_pix_xy(fb, i, line, v);
    }
}

void fb_gotorc(uint32_t r, uint32_t c) {
    fb_char_row = r;
    fb_char_col = c;
}

// TODO: test
void fb_next_rc(uint32_t * unsafe fb) {
    fb_char_col ++;
    if (fb_char_col*8 >= FB_HRES) {
        fb_char_col = 0;
        fb_char_row ++;
        if (fb_char_row*FONT_HEIGHT >= FB_VRES) {
            fb_char_row--;    // keep in last line
            fb_scroll_line(fb, FONT_HEIGHT);  // only scroll up when reach bottom of the screen
        }
    }
}

// TODO: test
void fb_next_row(uint32_t * unsafe fb) {
    fb_char_col = 0;
    fb_char_row ++;
    if (fb_char_row*FONT_HEIGHT >= FB_VRES) {
        fb_char_row--;    // keep in last line
        fb_scroll_line(fb, FONT_HEIGHT);  // only scroll up when reach bottom of the screen
    }
}

void fb_printc(uint32_t * unsafe fb, uint32_t ch) {
    unsigned char fontchln;

    if (ch == 0x0a) {
        fb_next_row(fb);
        return;
    } else if (ch == 0x0d) {
        fb_char_col = 0;
        return;
    } else if (ch == 0x08) {
        if (fb_char_col >0) {
            fb_char_col--;
            // space        
            // for (int ln = 0; ln < 10; ln++) {
            //     fontchln = 0;
            //     int msk = 0x80;
            //     for (int px = 0; px < 8; px++) {
            //         int bitval = (fontchln & msk) ? 1 : 0;
            //         fb_pix_xy(fb, fb_char_col*8+px, fb_char_row*FONT_HEIGHT+ln, bitval);
            //         msk >>= 1;
            //     }
            // }
        }
        return;
    } else if ((ch < 0x20) || (ch > 0x7e)) {
        ch = 0x20;
    }
    for (int ln = 0; ln < 10; ln++) {
        fontchln = font720[(ch-0x20)*10 + ln];
        int msk = 0x80;
        for (int px = 0; px < 8; px++) {
            int bitval = (fontchln & msk) ? 1 : 0;
            fb_pix_xy(fb, fb_char_col*8+px, fb_char_row*FONT_HEIGHT+ln, bitval);
            msk >>= 1;
        }
    }
    fb_next_rc(fb);   // point to next empty character cell
}

void fb_printc_rc(uint32_t * unsafe fb, uint32_t r, uint32_t c, uint32_t ch) {
    fb_gotorc(r,c);
    fb_printc(fb, ch);
}

void fb_prints(uint32_t * unsafe fb, char *str) {
    while (*str) {
        fb_printc(fb, *str);
        str++;
    }
}

void fb_prints_rc(uint32_t * unsafe fb, uint32_t r, uint32_t c, char * str) {
    fb_gotorc(r, c);
    fb_prints(fb, str);
}


#define GFXCMD_MSK         0xFF000000
#define GFXCMD_PIX_XY      0xF1000000     //0xF1XXXYYY
#define GFXCMD_CHAR        0xF2000000     //0xF2----CH                    CH = character
#define GFXCMD_CHAR_RC     0xF3000000     //0xF3CHRRCC                    RR = row, CC=col
#define GFXCMD_STR         0xF4000000     //0xF4000000 C0C1C2C3 C4C5C6C7 00000000  null terminated
#define GFXCMD_STR_RC      0xF5000000     //0xF500RRCC C0C1C2C3 C4C50000
#define GFXCMD_GOTO_RC     0xF6000000     //0xF600RRCC
#define GFXCMD_CLRSCR      0xF7000000     //0xF7000000
//
void gfx(uint32_t * unsafe fb, chanend cc_vga) {
    int cmd;

    while (1) {
        cc_vga :> cmd;
        switch (cmd & GFXCMD_MSK) {
            case (GFXCMD_PIX_XY): break;
            case (GFXCMD_CHAR):
                fb_printc(fb, cmd & 0xFF);
                break;
            case (GFXCMD_CHAR_RC):
                fb_printc_rc(fb, (cmd >> 8) & 0xFF, cmd & 0xFF, (cmd >> 16) & 0xFF);
                break;
            case (GFXCMD_STR_RC):
                fb_gotorc((cmd >> 8) & 0xFF, cmd & 0xFF);  // goto then fall thru
            case (GFXCMD_STR):
                char *pstr = strbuf;
                int data = cmd;
                int d0, d1, d2, d3;
                do {
                    cc_vga :> data;
                    *pstr = d0 = (data >> 24) & 0xFF; 
                    pstr++;
                    *pstr = d1 = (data >> 16) & 0xFF; 
                    pstr++;
                    *pstr = d2 = (data >>  8) & 0xFF; 
                    pstr++;
                    *pstr = d3 = (data >>  0) & 0xFF; 
                    pstr++;
                } while ((d0 != 0) && (d1 != 0) && (d2 != 0) && (d3 != 0));
                fb_prints(fb, strbuf);
                break;
            case (GFXCMD_GOTO_RC): break;
                fb_gotorc((cmd >> 8) & 0xFF, cmd & 0xFF);
                break;
            case (GFXCMD_CLRSCR): break;
                fb_clrscr(fb);
                break;
            default: break;
        }
    }
}

//-------------------------------------------------------------------------------------
// Tile0 app task
//-------------------------------------------------------------------------------------
void app_tsk(chanend cc_vga)
{
    uint32_t * unsafe p_fb;
    unsafe {
        p_fb = framebuf;
    }

    uint32_t frame_count = 0;
   
    printf("app tsk started\n");
    while(1) {    // stress test on writing and reading fraeme buffer at the same time.
        // Draw boot logo
        for (int i=0; i<32; i++) {
            for (int j=0; j<4; j++) {
                uint8_t byt = LOGO[i*4+j];
                for (int bit=0; bit<8; bit++) {
                    if (byt & (1 << (7-bit))) {
                        // fb_pix_xy(p_fb, 600+i*32+byt*8+bit, j, 1);
                        fb_pix_xy(p_fb, 600+j*8+bit, i, 1);
                    }
                    // printf("%d, %d\n",j*8+bit, i);
                }
            }
        }
        delay_milliseconds(100);  // wait 100ms to let other threads started
        gfx(p_fb, cc_vga);
        
    }
}

void video_init(void)
{
    //configure_clock_rate(blk_clk, 100, 4);      //25.175MHz :(
    configure_clock_ref(blk_clk, 2);      //100.7MHz / (2*2) = 25.175MHz :(
    configure_out_port( po_video, blk_clk, 0);  //3 port counters driven by falling edge of blk_clk
    // configure_out_port( po_vsync, blk_clk, 1);
    configure_out_port( po_hsync, blk_clk, 1);
    start_clock(blk_clk);
}

void video_scan_task(void)
{
    uint32_t * unsafe p_fb;
    unsafe {
        p_fb = framebuf;
    }
    uint32_t px_count;
    uint32_t pixel_w;

    //set_core_high_priority_on();
    video_init();
    printf("video init done\n");
    po_vsync <: 1;     //vsync is just io port
    po_hsync <: 1 @ px_count;    //time stamp first
    po_video <: 0;
    //for (int i=0; i<320; i++) pwxy(pw_fb_scan, 0, i, 0xff);
    //pw_fb_scan[0] = 0xFF000000;					//1st pixel
    //pw_fb_scan[320*240/4-1] = 0x000000FF;			//last pixel
    while(1) {
        //display.swap(pw_fb_scan);
        // from now on till (**), scan task can't use frame buffer anymore
        // --- VSYNC FRONT PORCH
        po_vsync <: 1;
        for (int ln=1; ln<=VDO_VS_FRONT_P; ln++)    // scan front porch number of lines
        {
            gen_hsync;
            // scan 1 line out
            for (uint32_t px=0; px<FB_HRES; px+= FB_PIXEL_PER_WORD) {
                po_video @ px_count <: 0;
                px_count += FB_PIXEL_PER_WORD;
            }
        }
       
        //--- VSYNC pulse low for 2 hline
        // Note that there is no HSYNC during VSYNC low time. BUG: is that a bug ?
        po_vsync <: 0;
        gen_hsync;
        for (uint32_t px=0; px<FB_HRES; px+= FB_PIXEL_PER_WORD) {
            po_video @ px_count <: 0;
            px_count += FB_PIXEL_PER_WORD;
        }

        gen_hsync;
        for (uint32_t px=0; px<FB_HRES; px+= FB_PIXEL_PER_WORD) {
            po_video @ px_count <: 0;
            px_count += FB_PIXEL_PER_WORD;
        }

        //--- VSYNC BACK PORCH
        po_vsync <: 1;
        for (int ln=1; ln<=VDO_VS_BACK_P; ln++)   // scan back porch number of lines
        {
            gen_hsync;
            for (uint32_t px=0; px<FB_HRES; px+= FB_PIXEL_PER_WORD) {
                po_video @ px_count <: 0x0;
                px_count += FB_PIXEL_PER_WORD;
            }
        }

		//=======================================================================
        //display.scan_take(pw_fb_scan);
        // (**) from now on, scan task has framebuffer memory back
        for (int ln=0; ln<FB_VRES; ln++) {
            // active video
            gen_hsync;
            for (uint32_t px=0; px < FB_HRES; px+= FB_PIXEL_PER_WORD) {
                unsafe {
                    pixel_w = *(p_fb + (ln*(FB_HRES/FB_PIXEL_PER_WORD)) + 
                            (px/FB_PIXEL_PER_WORD));
                }
                po_video @ px_count <: bitrev(pixel_w);          // make it shift MSB first
                //po_video @ px_count <: 0x10101010;
                px_count += FB_PIXEL_PER_WORD;
            }
            //po_video <: 0x00000000; // 8 pixel 0 during H FLYBACK
            //pw_fb_ln += (FB_HRES >> FB_PIXEL_PER_WORD_SHFT);
        }
    }
}

// int main()
// {
//     par {
//         on tile[0]: video_scan_task(framebuf);
//         on tile[0]: app_tsk(framebuf);
//     }
//     return 0;
// }
//
