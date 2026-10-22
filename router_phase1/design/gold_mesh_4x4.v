// 4x4 mesh of gold_router. Top module name and ports follow the TA rules.
// Node N = 4*y + x, (0,0) upper left, x to the right, y downward.
module gold_mesh_4x4 #(parameter PACKET_SIZE = 64) (
    input                      clk,
    input                      reset,
    input                      node0_pesi,
    output                     node0_peri,
    input  [PACKET_SIZE-1:0]   node0_pedi,
    output                     node0_peso,
    input                      node0_pero,
    output [PACKET_SIZE-1:0]   node0_pedo,
    output                     node0_polarity,
    input                      node1_pesi,
    output                     node1_peri,
    input  [PACKET_SIZE-1:0]   node1_pedi,
    output                     node1_peso,
    input                      node1_pero,
    output [PACKET_SIZE-1:0]   node1_pedo,
    output                     node1_polarity,
    input                      node2_pesi,
    output                     node2_peri,
    input  [PACKET_SIZE-1:0]   node2_pedi,
    output                     node2_peso,
    input                      node2_pero,
    output [PACKET_SIZE-1:0]   node2_pedo,
    output                     node2_polarity,
    input                      node3_pesi,
    output                     node3_peri,
    input  [PACKET_SIZE-1:0]   node3_pedi,
    output                     node3_peso,
    input                      node3_pero,
    output [PACKET_SIZE-1:0]   node3_pedo,
    output                     node3_polarity,
    input                      node4_pesi,
    output                     node4_peri,
    input  [PACKET_SIZE-1:0]   node4_pedi,
    output                     node4_peso,
    input                      node4_pero,
    output [PACKET_SIZE-1:0]   node4_pedo,
    output                     node4_polarity,
    input                      node5_pesi,
    output                     node5_peri,
    input  [PACKET_SIZE-1:0]   node5_pedi,
    output                     node5_peso,
    input                      node5_pero,
    output [PACKET_SIZE-1:0]   node5_pedo,
    output                     node5_polarity,
    input                      node6_pesi,
    output                     node6_peri,
    input  [PACKET_SIZE-1:0]   node6_pedi,
    output                     node6_peso,
    input                      node6_pero,
    output [PACKET_SIZE-1:0]   node6_pedo,
    output                     node6_polarity,
    input                      node7_pesi,
    output                     node7_peri,
    input  [PACKET_SIZE-1:0]   node7_pedi,
    output                     node7_peso,
    input                      node7_pero,
    output [PACKET_SIZE-1:0]   node7_pedo,
    output                     node7_polarity,
    input                      node8_pesi,
    output                     node8_peri,
    input  [PACKET_SIZE-1:0]   node8_pedi,
    output                     node8_peso,
    input                      node8_pero,
    output [PACKET_SIZE-1:0]   node8_pedo,
    output                     node8_polarity,
    input                      node9_pesi,
    output                     node9_peri,
    input  [PACKET_SIZE-1:0]   node9_pedi,
    output                     node9_peso,
    input                      node9_pero,
    output [PACKET_SIZE-1:0]   node9_pedo,
    output                     node9_polarity,
    input                      node10_pesi,
    output                     node10_peri,
    input  [PACKET_SIZE-1:0]   node10_pedi,
    output                     node10_peso,
    input                      node10_pero,
    output [PACKET_SIZE-1:0]   node10_pedo,
    output                     node10_polarity,
    input                      node11_pesi,
    output                     node11_peri,
    input  [PACKET_SIZE-1:0]   node11_pedi,
    output                     node11_peso,
    input                      node11_pero,
    output [PACKET_SIZE-1:0]   node11_pedo,
    output                     node11_polarity,
    input                      node12_pesi,
    output                     node12_peri,
    input  [PACKET_SIZE-1:0]   node12_pedi,
    output                     node12_peso,
    input                      node12_pero,
    output [PACKET_SIZE-1:0]   node12_pedo,
    output                     node12_polarity,
    input                      node13_pesi,
    output                     node13_peri,
    input  [PACKET_SIZE-1:0]   node13_pedi,
    output                     node13_peso,
    input                      node13_pero,
    output [PACKET_SIZE-1:0]   node13_pedo,
    output                     node13_polarity,
    input                      node14_pesi,
    output                     node14_peri,
    input  [PACKET_SIZE-1:0]   node14_pedi,
    output                     node14_peso,
    input                      node14_pero,
    output [PACKET_SIZE-1:0]   node14_pedo,
    output                     node14_polarity,
    input                      node15_pesi,
    output                     node15_peri,
    input  [PACKET_SIZE-1:0]   node15_pedi,
    output                     node15_peso,
    input                      node15_pero,
    output [PACKET_SIZE-1:0]   node15_pedo,
    output                     node15_polarity
);

    localparam P = PACKET_SIZE;

    // PE ports collected into buses (index = node number) so the routers
    // can be generated in a loop
    wire [15:0]     pe_si;
    wire [15:0]     pe_ri;
    wire [16*P-1:0] pe_di;
    wire [15:0]     pe_so;
    wire [15:0]     pe_ro;
    wire [16*P-1:0] pe_do;
    wire [15:0]     pe_polarity;

    assign pe_si[0]            = node0_pesi;
    assign node0_peri          = pe_ri[0];
    assign pe_di[0*P +: P]     = node0_pedi;
    assign node0_peso          = pe_so[0];
    assign pe_ro[0]            = node0_pero;
    assign node0_pedo          = pe_do[0*P +: P];
    assign node0_polarity      = pe_polarity[0];

    assign pe_si[1]            = node1_pesi;
    assign node1_peri          = pe_ri[1];
    assign pe_di[1*P +: P]     = node1_pedi;
    assign node1_peso          = pe_so[1];
    assign pe_ro[1]            = node1_pero;
    assign node1_pedo          = pe_do[1*P +: P];
    assign node1_polarity      = pe_polarity[1];

    assign pe_si[2]            = node2_pesi;
    assign node2_peri          = pe_ri[2];
    assign pe_di[2*P +: P]     = node2_pedi;
    assign node2_peso          = pe_so[2];
    assign pe_ro[2]            = node2_pero;
    assign node2_pedo          = pe_do[2*P +: P];
    assign node2_polarity      = pe_polarity[2];

    assign pe_si[3]            = node3_pesi;
    assign node3_peri          = pe_ri[3];
    assign pe_di[3*P +: P]     = node3_pedi;
    assign node3_peso          = pe_so[3];
    assign pe_ro[3]            = node3_pero;
    assign node3_pedo          = pe_do[3*P +: P];
    assign node3_polarity      = pe_polarity[3];

    assign pe_si[4]            = node4_pesi;
    assign node4_peri          = pe_ri[4];
    assign pe_di[4*P +: P]     = node4_pedi;
    assign node4_peso          = pe_so[4];
    assign pe_ro[4]            = node4_pero;
    assign node4_pedo          = pe_do[4*P +: P];
    assign node4_polarity      = pe_polarity[4];

    assign pe_si[5]            = node5_pesi;
    assign node5_peri          = pe_ri[5];
    assign pe_di[5*P +: P]     = node5_pedi;
    assign node5_peso          = pe_so[5];
    assign pe_ro[5]            = node5_pero;
    assign node5_pedo          = pe_do[5*P +: P];
    assign node5_polarity      = pe_polarity[5];

    assign pe_si[6]            = node6_pesi;
    assign node6_peri          = pe_ri[6];
    assign pe_di[6*P +: P]     = node6_pedi;
    assign node6_peso          = pe_so[6];
    assign pe_ro[6]            = node6_pero;
    assign node6_pedo          = pe_do[6*P +: P];
    assign node6_polarity      = pe_polarity[6];

    assign pe_si[7]            = node7_pesi;
    assign node7_peri          = pe_ri[7];
    assign pe_di[7*P +: P]     = node7_pedi;
    assign node7_peso          = pe_so[7];
    assign pe_ro[7]            = node7_pero;
    assign node7_pedo          = pe_do[7*P +: P];
    assign node7_polarity      = pe_polarity[7];

    assign pe_si[8]            = node8_pesi;
    assign node8_peri          = pe_ri[8];
    assign pe_di[8*P +: P]     = node8_pedi;
    assign node8_peso          = pe_so[8];
    assign pe_ro[8]            = node8_pero;
    assign node8_pedo          = pe_do[8*P +: P];
    assign node8_polarity      = pe_polarity[8];

    assign pe_si[9]            = node9_pesi;
    assign node9_peri          = pe_ri[9];
    assign pe_di[9*P +: P]     = node9_pedi;
    assign node9_peso          = pe_so[9];
    assign pe_ro[9]            = node9_pero;
    assign node9_pedo          = pe_do[9*P +: P];
    assign node9_polarity      = pe_polarity[9];

    assign pe_si[10]            = node10_pesi;
    assign node10_peri          = pe_ri[10];
    assign pe_di[10*P +: P]     = node10_pedi;
    assign node10_peso          = pe_so[10];
    assign pe_ro[10]            = node10_pero;
    assign node10_pedo          = pe_do[10*P +: P];
    assign node10_polarity      = pe_polarity[10];

    assign pe_si[11]            = node11_pesi;
    assign node11_peri          = pe_ri[11];
    assign pe_di[11*P +: P]     = node11_pedi;
    assign node11_peso          = pe_so[11];
    assign pe_ro[11]            = node11_pero;
    assign node11_pedo          = pe_do[11*P +: P];
    assign node11_polarity      = pe_polarity[11];

    assign pe_si[12]            = node12_pesi;
    assign node12_peri          = pe_ri[12];
    assign pe_di[12*P +: P]     = node12_pedi;
    assign node12_peso          = pe_so[12];
    assign pe_ro[12]            = node12_pero;
    assign node12_pedo          = pe_do[12*P +: P];
    assign node12_polarity      = pe_polarity[12];

    assign pe_si[13]            = node13_pesi;
    assign node13_peri          = pe_ri[13];
    assign pe_di[13*P +: P]     = node13_pedi;
    assign node13_peso          = pe_so[13];
    assign pe_ro[13]            = node13_pero;
    assign node13_pedo          = pe_do[13*P +: P];
    assign node13_polarity      = pe_polarity[13];

    assign pe_si[14]            = node14_pesi;
    assign node14_peri          = pe_ri[14];
    assign pe_di[14*P +: P]     = node14_pedi;
    assign node14_peso          = pe_so[14];
    assign pe_ro[14]            = node14_pero;
    assign node14_pedo          = pe_do[14*P +: P];
    assign node14_polarity      = pe_polarity[14];

    assign pe_si[15]            = node15_pesi;
    assign node15_peri          = pe_ri[15];
    assign pe_di[15*P +: P]     = node15_pedi;
    assign node15_peso          = pe_so[15];
    assign pe_ro[15]            = node15_pero;
    assign node15_pedo          = pe_do[15*P +: P];
    assign node15_polarity      = pe_polarity[15];

    // router side of each N/E/S/W output: so, do, and ri of each input
    wire [15:0]     n_so, e_so, s_so, w_so;
    wire [16*P-1:0] n_do, e_do, s_do, w_do;
    wire [15:0]     n_ri, e_ri, s_ri, w_ri;

    // what each router sees on its N/E/S/W ports: si, di from the
    // neighbor's output and ro from the neighbor's input
    wire [15:0]     n_si, e_si, s_si, w_si;
    wire [16*P-1:0] n_di, e_di, s_di, w_di;
    wire [15:0]     n_ro, e_ro, s_ro, w_ro;

    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : g_node

            // north port <-> south port of the node above (i-4)
            if (i >= 4) begin : g_north
                assign n_si[i]        = s_so[i-4];
                assign n_di[i*P +: P] = s_do[(i-4)*P +: P];
                assign n_ro[i]        = s_ri[i-4];
            end else begin : g_north_edge
                // top row: no neighbor, never receives, never sends
                assign n_si[i]        = 1'b0;
                assign n_di[i*P +: P] = {P{1'b0}};
                assign n_ro[i]        = 1'b0;
            end

            // south port <-> north port of the node below (i+4)
            if (i < 12) begin : g_south
                assign s_si[i]        = n_so[i+4];
                assign s_di[i*P +: P] = n_do[(i+4)*P +: P];
                assign s_ro[i]        = n_ri[i+4];
            end else begin : g_south_edge
                assign s_si[i]        = 1'b0;
                assign s_di[i*P +: P] = {P{1'b0}};
                assign s_ro[i]        = 1'b0;
            end

            // east port <-> west port of the node to the right (i+1)
            if (i % 4 != 3) begin : g_east
                assign e_si[i]        = w_so[i+1];
                assign e_di[i*P +: P] = w_do[(i+1)*P +: P];
                assign e_ro[i]        = w_ri[i+1];
            end else begin : g_east_edge
                assign e_si[i]        = 1'b0;
                assign e_di[i*P +: P] = {P{1'b0}};
                assign e_ro[i]        = 1'b0;
            end

            // west port <-> east port of the node to the left (i-1)
            if (i % 4 != 0) begin : g_west
                assign w_si[i]        = e_so[i-1];
                assign w_di[i*P +: P] = e_do[(i-1)*P +: P];
                assign w_ro[i]        = e_ri[i-1];
            end else begin : g_west_edge
                assign w_si[i]        = 1'b0;
                assign w_di[i*P +: P] = {P{1'b0}};
                assign w_ro[i]        = 1'b0;
            end

            // all routers share clk and reset, so all polarity outputs match
            gold_router #(
                .PACKET_SIZE (P),
                .X           (i % 4),
                .Y           (i / 4)
            ) u_router (
                .clk      (clk),
                .reset    (reset),
                .polarity (pe_polarity[i]),

                .nsi  (n_si[i]),  .nri  (n_ri[i]),  .ndi  (n_di[i*P +: P]),
                .nso  (n_so[i]),  .nro  (n_ro[i]),  .ndo  (n_do[i*P +: P]),

                .esi  (e_si[i]),  .eri  (e_ri[i]),  .edi  (e_di[i*P +: P]),
                .eso  (e_so[i]),  .ero  (e_ro[i]),  .edo  (e_do[i*P +: P]),

                .ssi  (s_si[i]),  .sri  (s_ri[i]),  .sdi  (s_di[i*P +: P]),
                .sso  (s_so[i]),  .sro  (s_ro[i]),  .sdo  (s_do[i*P +: P]),

                .wsi  (w_si[i]),  .wri  (w_ri[i]),  .wdi  (w_di[i*P +: P]),
                .wso  (w_so[i]),  .wro  (w_ro[i]),  .wdo  (w_do[i*P +: P]),

                .pesi (pe_si[i]), .peri (pe_ri[i]), .pedi (pe_di[i*P +: P]),
                .peso (pe_so[i]), .pero (pe_ro[i]), .pedo (pe_do[i*P +: P])
            );
        end
    endgenerate

endmodule
