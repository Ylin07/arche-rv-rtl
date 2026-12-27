module ram #(
    parameter int WORDS  = 8192,          // 32 KiB per bank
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
    (* ram_style = "block" *) logic [31:0] imem[WORDS];
    (* ram_style = "block" *) logic [31:0] dmem[WORDS];

    logic [31:0] dmem_raw;
    logic [3:0] bp_wstrb;
    logic [31:0] bp_wdata;

    always_ff @(posedge clk) begin
        imem_data <= imem[imem_addr];
        dmem_raw  <= dmem[dmem_raddr];

        if (dmem_wstrb[0]) dmem[dmem_waddr][7:0] <= dmem_wdata[7:0];
        if (dmem_wstrb[1]) dmem[dmem_waddr][15:8] <= dmem_wdata[15:8];
        if (dmem_wstrb[2]) dmem[dmem_waddr][23:16] <= dmem_wdata[23:16];
        if (dmem_wstrb[3]) dmem[dmem_waddr][31:24] <= dmem_wdata[31:24];

        bp_wstrb <= 4'd0;
        if (dmem_raddr == dmem_waddr) bp_wstrb <= dmem_wstrb;
        bp_wdata <= dmem_wdata;
    end

    always_comb begin
        dmem_rdata = dmem_raw;
        if (bp_wstrb[0]) dmem_rdata[7:0] = bp_wdata[7:0];
        if (bp_wstrb[1]) dmem_rdata[15:8] = bp_wdata[15:8];
        if (bp_wstrb[2]) dmem_rdata[23:16] = bp_wdata[23:16];
        if (bp_wstrb[3]) dmem_rdata[31:24] = bp_wdata[31:24];
    end

`ifndef SYNTHESIS
    string hexfile;
    initial begin
        for (int i = 0; i < WORDS; i++) begin
            imem[i] = 32'd0;
            dmem[i] = 32'd0;
        end
        if ($value$plusargs("hex=%s", hexfile)) begin
            $readmemh(hexfile, imem);
            $readmemh(hexfile, dmem);
        end
    end
`endif
endmodule
