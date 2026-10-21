# Port Naming

The naming follows the ring spec's **direction + signal** pattern (the ring spec uses `cwsi`, `ccwro`, ...). For the mesh, the directions are N/E/S/W/PE.

## 1. `gold_router` external ports

Our own choice; the TA rules do not check router port names.

Format: `<direction><signal>`

| Prefix | Meaning |
|---|---|
| `n` | North (up) |
| `e` | East (right) |
| `s` | South (down) |
| `w` | West (left) |
| `pe` | Local processing element |

| Suffix | Port dir | Meaning |
|---|---|---|
| `si` | input | send in: the sender has a valid packet |
| `ri` | output | ready in: my input buffer is empty, I can accept |
| `di` | input | data in: 64-bit packet |
| `so` | output | send out: I am sending a packet |
| `ro` | input | ready out: the receiver can accept |
| `do` | output | data out: 64-bit packet |

That gives 30 channel ports:

```
nsi  nri  ndi  nso  nro  ndo
esi  eri  edi  eso  ero  edo
ssi  sri  sdi  sso  sro  sdo
wsi  wri  wdi  wso  wro  wdo
pesi peri pedi peso pero pedo
```

plus `clk`, `reset`, `polarity`.

Rule of thumb: names ending in `i` belong to the **input channel** (packets coming in), and names ending in `o` belong to the **output channel** (packets going out). So `ri` is an output port that belongs to the input channel, same as in the ring spec.

## 2. Top level `gold_mesh_4x4`

Fixed by `Rules_for_student.txt`, section 2.

```
node<N>_pesi  node<N>_peri  node<N>_pedi
node<N>_peso  node<N>_pero  node<N>_pedo
node<N>_polarity                          (N = 0..15)
```

These map straight to the `pe*` ports of router N, where N = 4*y + x. All N/E/S/W ports are wired to neighbors inside the top level and are not exposed.

## 3. Inside the router

- **Port index:** 0 = N, 1 = E, 2 = S, 3 = W, 4 = PE. Every 5-bit vector uses this order (bit0 = N, bit4 = PE).
- **Packed buses:**
  - `in_si`, `in_ri`, `in_di`: the 5 input channels
  - `out_so`, `out_ro`, `out_do`: the 5 output channels
- **Request/grant:**
  - `in_req[i*5 + o]`: input i requests output o
  - `out_gnt[o*5 + i]`: output o grants input i
- **Submodule ports:**
  - `router_input_port`: `si`, `ri`, `di`, `req`, `pkt_out`, `gnt`
  - `router_output_port`: `req`, `pkt_in`, `gnt`, `so`, `ro`, `dout`
    (`dout` instead of `do` because `do` is a SystemVerilog keyword)
- **Buffers:** `vc0_buffer` / `vc1_buffer` with status bits `vc0_full` / `vc1_full`.
- **VC select:** `internal_vc` (= `polarity`) is forwarded inside the router this cycle; `external_vc` (= `~polarity`) is transferred on the channel.

## 4. Wiring in the top level

For node (x,y), the eastbound link:

```
(x,y).eso  ->  (x+1,y).wsi
(x,y).edo  ->  (x+1,y).wdi
(x,y).ero  <-  (x+1,y).wri
```

My east output connects to the west input of the neighbor on my right. The westbound link and the north/south links work the same way (south output -> neighbor's north input at (x, y+1)).

Ports on the mesh edge with no neighbor: input `si` = 0, `di` = 0; output `ro` = 0.
