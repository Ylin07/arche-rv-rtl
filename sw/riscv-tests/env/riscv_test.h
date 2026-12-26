#ifndef _ENV_RV32I_H
#define _ENV_RV32I_H

#define RVTEST_RV32U \
    .macro init;     \
    .endm

#define RVTEST_RV64U \
    .macro init;     \
    .endm

#define TESTNUM gp

#define RVTEST_CODE_BEGIN \
    .section .text.init;  \
    .globl _start;        \
_start:                   \
    li TESTNUM, 0;        \
    init;

#define RVTEST_CODE_END \
    ebreak

#define RVTEST_PASS       \
    la t0, tohost;        \
    li t1, 1;             \
    sw t1, 0(t0);         \
    ebreak

#define RVTEST_FAIL       \
1:  beqz TESTNUM, 1b;     \
    sll TESTNUM, TESTNUM, 1; \
    or TESTNUM, TESTNUM, 1;  \
    la t0, tohost;        \
    sw TESTNUM, 0(t0);    \
    ebreak

#define EXTRA_DATA

#define RVTEST_DATA_BEGIN                      \
    EXTRA_DATA                                 \
    .pushsection .tohost,"aw",@progbits;       \
    .align 4; .global tohost; tohost: .word 0; \
    .popsection;                               \
    .align 4; .global begin_signature; begin_signature:

#define RVTEST_DATA_END \
    .align 4; .global end_signature; end_signature:

#endif
