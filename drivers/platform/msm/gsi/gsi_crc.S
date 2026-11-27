/* SPDX-License-Identifier: GPL-2.0-only */
/* genksyms cannot derive this by-value packed-union prototype's CRC.
 * Module.symvers records zero for this export.  Keep the weak absolute
 * CRC definition in a separate object so the kcrctab relocation remains
 * a reference to a global absolute symbol for LLD.
 */
    .globl __crc_gsi_write_channel_scratch
    .set __crc_gsi_write_channel_scratch, 0
