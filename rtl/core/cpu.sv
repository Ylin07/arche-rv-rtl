module cpu
    import rv::*;
#(
    parameter logic [31:0] RESET_PC = 32'h8000_0000
) (
    input  logic        clk,
    input  logic        rst,
    output logic [31:0] imem_addr,
    input  logic [31:0] imem_data,
    output logic [31:0] dmem_addr,
    output logic        dmem_re,
    output logic [ 3:0] dmem_wstrb,
    output logic [31:0] dmem_wdata,
    input  logic [31:0] dmem_rdata,
    output logic        ebreak
);
    // Program counter
    logic [31:0] pc;
    logic [31:0] pc4;
    logic [31:0] next_pc;

    assign imem_addr = pc;
    assign pc4       = pc + 32'd4;

    always_ff @(posedge clk) begin
        if (rst) begin
            pc <= RESET_PC;
        end else begin
            pc <= next_pc;
        end
    end

    // Decode
    logic  [ 4:0] rs1;
    logic  [ 4:0] rs2;
    logic  [ 4:0] rd;
    logic  [ 2:0] funct3;
    logic  [31:0] imm;
    ctrl_t        ctrl;

    decode u_decode (
        .inst  (imem_data),
        .rs1   (rs1),
        .rs2   (rs2),
        .rd    (rd),
        .funct3(funct3),
        .imm   (imm),
        .ctrl  (ctrl)
    );

    assign dmem_re = ctrl.load;
    assign ebreak  = ctrl.ebreak;

    // Register file
    logic [31:0] rdata1;
    logic [31:0] rdata2;
    logic [31:0] wdata;

    regfile u_regfile (
        .clk   (clk),
        .rst   (rst),
        .rs1   (rs1),
        .rs2   (rs2),
        .rdata1(rdata1),
        .rdata2(rdata2),
        .we    (ctrl.regwe),
        .rd    (rd),
        .wdata (wdata)
    );

    // ALU
    logic [31:0] alu_a;
    logic [31:0] alu_b;
    logic [31:0] alu_res;

    assign alu_a = ctrl.usepc ? pc : rdata1;
    assign alu_b = ctrl.useimm ? imm : rdata2;

    alu u_alu (
        .a     (alu_a),
        .b     (alu_b),
        .op    (ctrl.aluop),
        .result(alu_res)
    );

    // Branch comparator
    logic taken;
    always_comb begin
        case (funct3)
            3'b000:  taken = (rdata1 == rdata2);
            3'b001:  taken = (rdata1 != rdata2);
            3'b100:  taken = ($signed(rdata1) < $signed(rdata2));
            3'b101:  taken = ($signed(rdata1) >= $signed(rdata2));
            3'b110:  taken = (rdata1 < rdata2);
            3'b111:  taken = (rdata1 >= rdata2);
            default: taken = 1'b0;
        endcase
    end

    // Next PC select
    always_comb begin
        if (ctrl.jalr) begin
            next_pc = {alu_res[31:1], 1'b0};
        end else if (ctrl.jal || (ctrl.branch && taken)) begin
            next_pc = alu_res;
        end else begin
            next_pc = pc4;
        end
    end

    // Load-store unit
    logic [31:0] load_data;
    assign dmem_addr = alu_res;

    lsu u_lsu (
        .offset   (alu_res[1:0]),
        .funct3   (funct3),
        .store    (ctrl.store),
        .wdata    (rdata2),
        .mem_rdata(dmem_rdata),
        .mem_wstrb(dmem_wstrb),
        .mem_wdata(dmem_wdata),
        .rdata    (load_data)
    );

    // Writeback mux
    always_comb begin
        case (ctrl.rdsrc)
            RD_ALU:  wdata = alu_res;
            RD_MEM:  wdata = load_data;
            RD_PC4:  wdata = pc4;
            default: wdata = 32'd0;
        endcase
    end
endmodule
