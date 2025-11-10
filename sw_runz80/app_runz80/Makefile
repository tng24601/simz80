#TARGET = XCORE-200-EXPLORER
#TARGET = XCORE-AI-EXPLORER
TARGET = xvf3600_qf60_usb.xn
APP_NAME = app_blank 
USED_MODULES = lib_logging lib_xassert lib_uart
XCC_FLAGS = -I../../.. -O2 -DDEBUG_PRINT_ENABLE=1 -report -DUSB_TILE=tile[1]

XCORE_ARM_PROJECT = 0

VERBOSE = 0

XMOS_MAKE_PATH ?= ../..
-include $(XMOS_MAKE_PATH)/xcommon/module_xcommon/build/Makefile.common
