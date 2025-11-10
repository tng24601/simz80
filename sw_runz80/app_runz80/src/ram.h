#ifndef RAM_H
#define RAM_H

/* see main.c for definition */

#ifndef RAM_FAST
static uint8_t RAM[MEMSIZE];			// Definition of the emulated RAM

uint8_t * _RamSysAddr(uint16_t address) {
	return(&RAM[address]);
}

uint8_t _RamRead(uint16_t address) {
	return(RAM[address]);
}

uint16_t _RamRead16(uint16_t address) {
	return(RAM[address] + (RAM[address + 1] << 8));
}

void _RamWrite(uint16_t address, uint8_t value) {
	RAM[address] = value;
}

void _RamWrite16(uint16_t address, uint16_t value) {
	// Z80 is a "little indian" (8 bit era joke)
	_RamWrite(address, value & 0xff);
	_RamWrite(address + 1, (value >> 8) & 0xff);
}
#endif

#endif
