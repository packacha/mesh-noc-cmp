| Bug we put in | Sets that failed |
|---|---|
| CPU: address bit 16 alone selects the NIC | g_addrmap |
| CPU: NIC loads and stores also go to the data memory (memEn, memWrEn not blocked) | f_all2all, f_all2all_vc, f_samedst, f_reserved, g_addrmap, h_blockstart, h_blockeach, h_hotspot, i_irregular |
| NIC: frees the output buffer without checking net_ro (loses packets when blocked) | h_blockstart, h_blockeach, h_hotspot |
| NIC: a store to 00 empties the input buffer | g_addrmap |
| router: input buffers not cleared by reset | f_all2all, f_all2all_vc, f_samedst, f_reserved, g_addrmap, h_blockstart, h_blockeach, h_hotspot, i_irregular |
| router: every hop clears reserved bit 7 | f_reserved |
| router: arbiter never rotates (fixed priority) | none |

The last bug is not found by these programs: all packets still arrive, only the order and the waiting time change. The rotating priority is a fairness rule, it was checked by our Part 1 router testbench (every output with all possible requesters at the same time). The other 6 bugs are found.
