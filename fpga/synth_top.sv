// Minimal wrapper for Vivado resource & timing evaluation (no board pins needed)
module synth_top (
    input  logic clk,
    input  logic rst,
    output logic ebreak
);
    logic [31:0] imem_addr;
    logic [31:0] imem_data;
    logic [31:0] dmem_raddr;
    logic [31:0] dmem_waddr;
    logic        dmem_re;
    logic [ 3:0] dmem_wstrb;
    logic [31:0] dmem_wdata;
    logic [31:0] dmem_rdata;

    (* DONT_TOUCH = "true" *)
    cpu u_cpu (
        .clk       (clk),
        .rst       (rst),
        .imem_addr (imem_addr),
        .imem_data (imem_data),
        .dmem_raddr(dmem_raddr),
        .dmem_waddr(dmem_waddr),
        .dmem_re   (dmem_re),
        .dmem_wstrb(dmem_wstrb),
        .dmem_wdata(dmem_wdata),
        .dmem_rdata(dmem_rdata),
        .ebreak    (ebreak)
    );

    (* DONT_TOUCH = "true" *)
    ram u_ram (
        .clk       (clk),
        .imem_addr (imem_addr[14:2]),
        .imem_data (imem_data),
        .dmem_raddr(dmem_raddr[14:2]),
        .dmem_waddr(dmem_waddr[14:2]),
        .dmem_wstrb(dmem_wstrb),
        .dmem_wdata(dmem_wdata),
        .dmem_rdata(dmem_rdata)
    );
endmodule
