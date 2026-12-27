module ram #(
    parameter int WORDS  = 16384,         // 64 KiB
    parameter int AWIDTH = $clog2(WORDS)
) (
    input  logic              clk,
    input  logic [AWIDTH-1:0] imem_addr,
    output logic [      31:0] imem_data,
    input  logic [AWIDTH-1:0] dmem_raddr,
    input  logic [AWIDTH-1:0] dmem_waddr,
    input  logic [       3:0] dmem_wstrb,
    input  logic [      31:0] dmem_wdata,
    output logic [      31:0] dmem_rdata
);
    logic [31:0] mem[WORDS];

    // Synchronous read (infers native Xilinx Block RAM on Zynq-7020)
    always_ff @(posedge clk) begin
        imem_data  <= mem[imem_addr];
        dmem_rdata <= mem[dmem_raddr];

        if (dmem_wstrb[0]) mem[dmem_waddr][7:0] <= dmem_wdata[7:0];
        if (dmem_wstrb[1]) mem[dmem_waddr][15:8] <= dmem_wdata[15:8];
        if (dmem_wstrb[2]) mem[dmem_waddr][23:16] <= dmem_wdata[23:16];
        if (dmem_wstrb[3]) mem[dmem_waddr][31:24] <= dmem_wdata[31:24];

        // Write-first bypass when reading and writing the same word
        if (dmem_raddr == dmem_waddr) begin
            if (dmem_wstrb[0]) dmem_rdata[7:0] <= dmem_wdata[7:0];
            if (dmem_wstrb[1]) dmem_rdata[15:8] <= dmem_wdata[15:8];
            if (dmem_wstrb[2]) dmem_rdata[23:16] <= dmem_wdata[23:16];
            if (dmem_wstrb[3]) dmem_rdata[31:24] <= dmem_wdata[31:24];
        end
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
