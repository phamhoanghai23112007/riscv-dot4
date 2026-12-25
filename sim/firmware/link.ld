/* Where code and data live: one 128 KB RAM starting at address 0 */
MEMORY { RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 128K }

SECTIONS {
    .text : {
        *(.text.start)        /* start.S must be first: CPU begins at 0 */
        *(.text*)
        *(.rodata*)
        *(.srodata*)
    } > RAM
    .data : { *(.data*) *(.sdata*) } > RAM
    .bss  : { *(.bss*) *(.sbss*) *(COMMON) } > RAM
    _end = .;
}
