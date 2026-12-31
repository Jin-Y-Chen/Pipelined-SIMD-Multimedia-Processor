////////////////////////////////////////////////////////////
// Fibonacci in the low 16 bits. Restart from 0, 1 when the
// next term would exceed 0xFFFF. Last term is 46368.
////////////////////////////////////////////////////////////

start:
AND r0, r0, r1          // a = 0
AND r0, r0, r2
LDI r2, 0, 0x0001       // b = 1
LDI r4, 0, 0xFFFF       // unsigned 16-bit max

loop:
AU  r1, r2, r3          // next = a + b
BGT r3, r4, start       // next > 65535: start over
OR  r2, r0, r1          // a = b
OR  r3, r0, r2          // b = next
JMP loop
