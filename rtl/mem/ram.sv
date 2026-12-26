module ram #(
    parameter int WORDS  = 16384,         // 64 KiB
    parameter int AWIDTH = $clog2(WORDS)
) (
    input  logic              clk,
    input  logic [AWIDTH-1:0] imem_addr,
    output logic [      31:0] imem_data,
    input  logic [AWIDTH-1:0] dmem_addr,
    input  logic [       3:0] dmem_wstrb,
    input  logic [      31:0] dmem_wdata,
    output logic [      31:0] dmem_rdata
);
    logic [31:0] mem[WORDS];

    assign imem_data  = mem[imem_addr];
    assign dmem_rdata = mem[dmem_addr];

    always_ff @(posedge clk) begin
        if (dmem_wstrb[0]) mem[dmem_addr][7:0] <= dmem_wdata[7:0];
        if (dmem_wstrb[1]) mem[dmem_addr][15:8] <= dmem_wdata[15:8];
        if (dmem_wstrb[2]) mem[dmem_addr][23:16] <= dmem_wdata[23:16];
        if (dmem_wstrb[3]) mem[dmem_addr][31:24] <= dmem_wdata[31:24];
    end

`ifndef SYNTHESIS
    string hexfile;
    initial begin
        for (int i = 0; i < WORDS; i++) begin
            mem[i] = 32'd0;
        end
        if ($value$plusargs("hex=%s", hexfile)) begin
            $readmemh(hexfile, mem);
        end
    end
`endif
endmodule
