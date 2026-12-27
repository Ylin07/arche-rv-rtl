module regfile (
    input  logic        clk,
    input  logic        rst,
    input  logic [ 4:0] rs1,
    input  logic [ 4:0] rs2,
    output logic [31:0] rdata1,
    output logic [31:0] rdata2,
    input  logic        we,
    input  logic [ 4:0] rd,
    input  logic [31:0] wdata
);
    logic [31:0] regs[32];

    // Combinational read with same-cycle write-through; x0 is hardwired to 0
    always_comb begin
        rdata1 = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
        rdata2 = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

        if (we && rd != 5'd0) begin
            if (rd == rs1) rdata1 = wdata;
            if (rd == rs2) rdata2 = wdata;
        end
    end

    // Synchronous write on rising clock edge
    always_ff @(posedge clk) begin
        if (rst) begin
            for (int i = 0; i < 32; i++) begin
                regs[i] <= 32'd0;
            end
        end else if (we && rd != 5'd0) begin
            regs[rd] <= wdata;
        end
    end
endmodule
