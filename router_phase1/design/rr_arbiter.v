// Rotating priority arbiter, one per output VC.
// Lecture 8: highest priority requester wins; priority only rotates when
// there is contention (winner goes to lowest). Separate copy per VC.
module rr_arbiter #(
    parameter N = 5
) (
    input              clk,
    input              reset,
    input              enable,      // this VC is the internal VC this cycle
    input              grant_ok,    // output buffer of this VC is empty
    input  [N-1:0]     req,
    output [N-1:0]     grant
);

    // one-hot, bit i = requester i has highest priority
    reg  [N-1:0]   priority_onehot;

    // {req,req} - priority clears the first request at/after the priority
    // bit, so this picks the winner with wrap-around and no for loop
    wire [2*N-1:0] req_double   = {req, req};
    wire [2*N-1:0] grant_double = req_double &
                                  ~(req_double - {{N{1'b0}}, priority_onehot});
    wire [N-1:0]   winner       = grant_double[N-1:0] | grant_double[2*N-1:N];

    // grant is combinational (Mealy) so a packet can move in one cycle
    wire           grant_allowed = enable & grant_ok;
    assign grant = grant_allowed ? winner : {N{1'b0}};

    // more than one request at the same time
    wire           contention = |(req & (req - {{(N-1){1'b0}}, 1'b1}));

    always @(posedge clk) begin
        if (reset) begin
            priority_onehot <= {{(N-1){1'b0}}, 1'b1};   // N port first after reset
        end else if (grant_allowed && contention) begin
            // winner becomes lowest priority
            priority_onehot <= {winner[N-2:0], winner[N-1]};
        end
    end

endmodule
