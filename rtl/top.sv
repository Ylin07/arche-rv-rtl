module top (
    input  logic        clk,
    input  logic        rst,
    output logic [31:0] imem_addr,
    output logic [31:0] imem_data,
    output logic [31:0] dmem_raddr,
    output logic [31:0] dmem_addr,
    output logic        dmem_re,
    output logic [ 3:0] dmem_wstrb,
    output logic [31:0] dmem_wdata,
    output logic        ebreak
);
    logic [31:0] dmem_rdata;

    cpu u_cpu (
        .clk       (clk),
        .rst       (rst),
        .imem_addr (imem_addr),
        .imem_data (imem_data),
        .dmem_raddr(dmem_raddr),
        .dmem_waddr(dmem_addr),
        .dmem_re   (dmem_re),
        .dmem_wstrb(dmem_wstrb),
        .dmem_wdata(dmem_wdata),
        .dmem_rdata(dmem_rdata),
        .ebreak    (ebreak)
    );

    ram u_ram (
        .clk       (clk),
        .imem_addr (imem_addr[15:2]),
        .imem_data (imem_data),
        .dmem_raddr(dmem_raddr[15:2]),
        .dmem_waddr(dmem_addr[15:2]),
        .dmem_wstrb(dmem_wstrb),
        .dmem_wdata(dmem_wdata),
        .dmem_rdata(dmem_rdata)
    );
endmodule
