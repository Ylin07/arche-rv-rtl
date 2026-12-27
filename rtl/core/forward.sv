module forward (
    input  logic [ 4:0] rs1,
    input  logic [ 4:0] rs2,
    input  logic [31:0] reg_rdata1,
    input  logic [31:0] reg_rdata2,
    input  logic        mem_we,
    input  logic [ 4:0] mem_rd,
    input  logic [31:0] mem_wdata,
    input  logic        wb_we,
    input  logic [ 4:0] wb_rd,
    input  logic [31:0] wb_wdata,
    output logic [31:0] rdata1,
    output logic [31:0] rdata2
);
    always_comb begin
        rdata1 = reg_rdata1;
        if (wb_we && wb_rd != 5'd0 && wb_rd == rs1) rdata1 = wb_wdata;
        if (mem_we && mem_rd != 5'd0 && mem_rd == rs1) rdata1 = mem_wdata;

        rdata2 = reg_rdata2;
        if (wb_we && wb_rd != 5'd0 && wb_rd == rs2) rdata2 = wb_wdata;
        if (mem_we && mem_rd != 5'd0 && mem_rd == rs2) rdata2 = mem_wdata;
    end
endmodule
