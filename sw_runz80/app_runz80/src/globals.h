#ifndef GLOBALS_H
#define GLOBALS_H

/* Definition for enabling incrementing the R register for each M1 cycle */
#define DO_INCR

/* Definitions for file/console based debugging */
//#define DEBUG				// Enables the internal debugger (enabled by default on vstudio debug builds)
//#define iDEBUG			// Enables instruction logging onto iDebug.log (for development debug only)
//#define DEBUGLOG			// Writes extensive call trace information to RunCPM.log
//#define CONSOLELOG		// Writes debug information to console instead of file
//#define LOGBIOS_NOT 01	// If defined will not log this BIOS function number
//#define LOGBIOS_ONLY 02	// If defines will log only this BIOS function number
//#define LOGBDOS_NOT 06	// If defined will not log this BDOS function number
//#define LOGBDOS_ONLY 22	// If defines will log only this BDOS function number
#define LogName "RunCPM.log"

#define STR_HELPER(x) #x
#define STR(x) STR_HELPER(x)
#define CCPHEAD		"\r\nRunZ80 Starts ...\r\n"

#define NOSLASH			// Will translate '/' to '_' on filenames to prevent directory errors

#define NOHIGHUSER		// Prevents the creation of user folders above 'F' (15) by programs
						// Original CP/M BDOS allows it, but I prefer to keep the folders clean

/* Definition for CP/M 2.2 user number support */

#define BATCHA			// If this is defined, the $$$.SUB will be looked for on drive A:
//#define BATCH0		// If this is defined, the $$$.SUB will be looked for on user area 0
						// The default behavior of DRI's CP/M 2.2 was to have $$$.SUB created on the current drive/user while looking for it
						// on drive A: current user, which made it complicated to run SUBMITs when not logged to drive A: user 0

/* Some environment and type definitions */

#ifndef TRUE
#define FALSE 0
#define TRUE 1
#endif

typedef signed char     int8_t;
typedef signed short    int16_t;
typedef signed int      int32_t;
typedef unsigned char   uint8_t;
typedef unsigned short  uint16_t;
typedef unsigned int    uint32_t;

//tng added
typedef unsigned char   uint8;
typedef unsigned short  uint16;

#define LOW_DIGIT(x)     ((x) & 0xf)
#define HIGH_DIGIT(x)    (((x) >> 4) & 0xf)
#define LOW_REGISTER(x)  ((x) & 0xff)
#define HIGH_REGISTER(x) (((x) >> 8) & 0xff)

#define SET_LOW_REGISTER(x, v)  x = (((x) & 0xff00) | ((v) & 0xff))
#define SET_HIGH_REGISTER(x, v) x = (((x) & 0xff) | (((v) & 0xff) << 8))

#define WORD16(x)	((x) & 0xffff)

/* CP/M memory definitions */
#define RAM_FAST	// If this is defined, all RAM function calls become direct access (see below)
					// This saves about 2K on the Arduino code and should bring speed improvements

#define TPASIZE 60	// Can be 60 for CP/M 2.2 compatibility or more, up to 64 for extra memory
					// Values other than 60 or 64 would require rebuilding the CCP
					// For TPASIZE<60 CCP ORG = (SIZEK * 1024) - 0x0C00

#define MEMSIZE 64 * 1024	// RAM(plus ROM) needs to be 64K to avoid compatibility issues

#ifdef RAM_FAST		// Makes all function calls to memory access into direct RAM access (less calls / less code)
	static uint8_t RAM[MEMSIZE];
	#define _RamSysAddr(a)		&RAM[a]
	#define _RamRead(a)			RAM[a]
	#define _RamRead16(a)		((RAM[(a & 0xffff) + 1] << 8) | RAM[a & 0xffff])
	#define _RamWrite(a, v)		RAM[a] = v
	#define _RamWrite16(a, v)	RAM[a] = (v) & 0xff; RAM[a + 1] = (v) >> 8
#endif

/* Definition of global variables */
static uint8_t	filename[17];		// Current filename in host filesystem format
static uint8_t	newname[17];		// New filename in host filesystem format
static uint8_t	fcbname[13];		// Current filename in CP/M format
static uint8_t	pattern[13];		// File matching pattern in CP/M format
static uint16_t dmaAddr = 0x0080;	// Current dmaAddr
static uint8_t	oDrive = 0;			// Old selected drive
static uint8_t	cDrive = 0;			// Currently selected drive
static uint8_t	userCode = 0;		// Current user code
static uint16_t	roVector = 0;
static uint16_t	loginVector = 0;
static uint8_t	allUsers = FALSE;	// true when dr is '?' in BDOS search first
static uint8_t	allExtents = FALSE;	// true when ex is '?' in BDOS search first
static uint8_t	currFindUser = 0;	// user number of current directory in BDOS search first on all user numbers
static uint8_t	blockShift;			// disk allocation block shift
static uint8_t	blockMask;			// disk allocation block mask
static uint8_t	extentMask;			// disk extent mask
static uint16_t	firstBlockAfterDir;	// first allocation block after directory
static uint16_t	numAllocBlocks;		// # of allocation blocks on disk
static uint8_t	extentsPerDirEntry;	// # of logical (16K) extents in a directory entry
#define logicalExtentBytes (16*1024UL)
static uint16_t	physicalExtentBytes;// # bytes described by 1 directory entry

#define tohex(x)	((x) < 10 ? (x) + 48 : (x) + 87)

/* Definition of externs to prevent precedence compilation errors */
#ifdef __cplusplus // If building on Arduino
extern "C"
{
#endif

#ifndef RAM_FAST
	extern uint8_t* _RamSysAddr(uint16 address);
	extern void _RamWrite(uint16 address, uint8 value);
#endif

	//extern void _puts(const char* str);

#ifdef __cplusplus // If building on Arduino
}
#endif

#endif
