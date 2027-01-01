module cpu
    import rv::*;
#(
    parameter logic [31:0] RESET_PC = 32'h8000_0000
) (
    input  logic        clk,
    input  logic        rst,
    output logic [31:0] imem_addr,
    input  logic [31:0] imem_data,
    output logic [31:0] dmem_raddr,
    output logic [31:0] dmem_waddr,
    output logic        dmem_re,
    output logic [ 3:0] dmem_wstrb,
    output logic [31:0] dmem_wdata,
    input  logic [31:0] dmem_rdata,
    output logic        ebreak
);
    logic          ifid_valid;
    logic   [31:0] ifid_pc;
    logic   [31:0] ifid_pc4;
    idex_t         idex;
    exmem_t        exmem;
    memwb_t        memwb;

    logic          load_use;
    logic          md_busy;
    logic          stall;
    logic          redirect;
    logic   [31:0] target_pc;

    // ------------------------------------------------------------
    // IF: Instruction Fetch (synchronous BRAM)
    // ------------------------------------------------------------
    logic   [31:0] pc;
    logic   [31:0] fetch_pc;

    always_comb begin
        fetch_pc = pc;
        if (stall) fetch_pc = ifid_pc;
        if (redirect) fetch_pc = target_pc;
        if (rst) fetch_pc = RESET_PC;
    end

    assign imem_addr = fetch_pc;

    logic [31:0] pc_next;
    logic [31:0] target_pc4;

    assign pc_next    = pc + 32'd4;
    assign target_pc4 = target_pc + 32'd4;

    always_ff @(posedge clk) begin
        if (rst) begin
            pc         <= RESET_PC;
            ifid_pc    <= RESET_PC;
            ifid_pc4   <= RESET_PC + 32'd4;
            ifid_valid <= 1'b0;
        end else begin
            ifid_pc    <= fetch_pc;
            ifid_valid <= 1'b1;

            if (redirect) begin
                pc       <= target_pc4;
                ifid_pc4 <= target_pc4;
            end else if (stall) begin
                pc       <= ifid_pc + 32'd4;
                ifid_pc4 <= ifid_pc + 32'd4;
            end else begin
                pc       <= pc_next;
                ifid_pc4 <= pc_next;
            end
        end
    end

    // ------------------------------------------------------------
    // ID: Decode & Register Read
    // ------------------------------------------------------------
    logic [31:0] id_inst;
    always_comb begin
        id_inst = 32'h0000_0013;  // NOP
        if (ifid_valid) id_inst = imem_data;
    end

    logic  [ 4:0] rs1;
    logic  [ 4:0] rs2;
    logic  [ 4:0] rd;
    logic  [ 2:0] funct3;
    logic  [31:0] imm;
    logic         users1;
    logic         users2;
    ctrl_t        ctrl;

    decode u_decode (
        .inst  (id_inst),
        .rs1   (rs1),
        .rs2   (rs2),
        .rd    (rd),
        .funct3(funct3),
        .imm   (imm),
        .users1(users1),
        .users2(users2),
        .ctrl  (ctrl)
    );

    assign load_use = idex.ctrl.load && idex.rd != 5'd0 &&
                      ((users1 && idex.rd == rs1) || (users2 && idex.rd == rs2));
    assign stall = load_use || md_busy;

    logic [31:0] rdata1;
    logic [31:0] rdata2;

    regfile u_regfile (
        .clk   (clk),
        .rst   (rst),
        .rs1   (rs1),
        .rs2   (rs2),
        .rdata1(rdata1),
        .rdata2(rdata2),
        .we    (memwb.regwe),
        .rd    (memwb.rd),
        .wdata (memwb.wdata)
    );

    always_ff @(posedge clk) begin
        if (rst || redirect) begin
            idex <= '0;
        end else if (md_busy) begin
            idex <= idex;
        end else if (load_use) begin
            idex <= '0;
        end else begin
            idex.pc     <= ifid_pc;
            idex.pc4    <= ifid_pc4;
            idex.rdata1 <= rdata1;
            idex.rdata2 <= rdata2;
            idex.imm    <= imm;
            idex.rs1    <= rs1;
            idex.rs2    <= rs2;
            idex.rd     <= rd;
            idex.funct3 <= funct3;
            idex.ctrl   <= ctrl;
        end
    end

    // ------------------------------------------------------------
    // EX: Forward, Execute & Branch Resolve
    // ------------------------------------------------------------
    logic [31:0] mem_fwd;
    always_comb begin
        mem_fwd = exmem.res;
        if (exmem.rdsrc == RD_PC4) mem_fwd = exmem.pc4;
    end

    logic [31:0] ex_rdata1;
    logic [31:0] ex_rdata2;

    forward u_forward (
        .rs1       (idex.rs1),
        .rs2       (idex.rs2),
        .reg_rdata1(idex.rdata1),
        .reg_rdata2(idex.rdata2),
        .mem_we    (exmem.regwe && !exmem.load),
        .mem_rd    (exmem.rd),
        .mem_wdata (mem_fwd),
        .wb_we     (memwb.regwe),
        .wb_rd     (memwb.rd),
        .wb_wdata  (memwb.wdata),
        .rdata1    (ex_rdata1),
        .rdata2    (ex_rdata2)
    );

    logic [31:0] alu_a;
    logic [31:0] alu_b;
    logic [31:0] alu_res;

    always_comb begin
        alu_a = ex_rdata1;
        if (idex.ctrl.usepc) alu_a = idex.pc;
        alu_b = ex_rdata2;
        if (idex.ctrl.useimm) alu_b = idex.imm;
    end

    alu u_alu (
        .a     (alu_a),
        .b     (alu_b),
        .op    (idex.ctrl.aluop),
        .result(alu_res)
    );


    logic [31:0] md_res;

    muldiv u_muldiv (
        .clk   (clk),
        .rst   (rst),
        .start (idex.ctrl.muldiv),
        .funct3(idex.funct3),
        .a     (ex_rdata1),
        .b     (ex_rdata2),
        .busy  (md_busy),
        .result(md_res)
    );

    logic [31:0] ex_res;
    always_comb begin
        ex_res = alu_res;
        if (idex.ctrl.muldiv) ex_res = md_res;
    end
    logic taken;
    always_comb begin
        case (idex.funct3)
            3'b000:  taken = (ex_rdata1 == ex_rdata2);
            3'b001:  taken = (ex_rdata1 != ex_rdata2);
            3'b100:  taken = ($signed(ex_rdata1) < $signed(ex_rdata2));
            3'b101:  taken = ($signed(ex_rdata1) >= $signed(ex_rdata2));
            3'b110:  taken = (ex_rdata1 < ex_rdata2);
            3'b111:  taken = (ex_rdata1 >= ex_rdata2);
            default: taken = 1'b0;
        endcase
    end

    // Dedicated PC+imm adder for branch/jal
    logic [31:0] pc_imm;
    assign pc_imm = idex.pc + idex.imm;

    assign redirect = !md_busy && (idex.ctrl.jalr || idex.ctrl.jal || (idex.ctrl.branch && taken));
    assign dmem_raddr = alu_res;

    always_comb begin
        target_pc = pc_imm;
        if (idex.ctrl.jalr) target_pc = {alu_res[31:1], 1'b0};
    end

    always_ff @(posedge clk) begin
        if (rst || md_busy) begin
            exmem <= '0;
        end else begin
            exmem.pc4    <= idex.pc4;
            exmem.res    <= ex_res;
            exmem.wdata  <= ex_rdata2;
            exmem.rd     <= idex.rd;
            exmem.funct3 <= idex.funct3;
            exmem.rdsrc  <= idex.ctrl.rdsrc;
            exmem.regwe  <= idex.ctrl.regwe;
            exmem.load   <= idex.ctrl.load;
            exmem.store  <= idex.ctrl.store;
            exmem.ebreak <= idex.ctrl.ebreak;
        end
    end

    // ------------------------------------------------------------
    // MEM: Data Memory Access & Writeback Select
    // ------------------------------------------------------------
    logic [31:0] load_data;
    logic [31:0] wb_data;

    assign dmem_waddr = exmem.res;
    assign dmem_re    = exmem.load;

    lsu u_lsu (
        .offset   (exmem.res[1:0]),
        .funct3   (exmem.funct3),
        .store    (exmem.store),
        .wdata    (exmem.wdata),
        .mem_rdata(dmem_rdata),
        .mem_wstrb(dmem_wstrb),
        .mem_wdata(dmem_wdata),
        .rdata    (load_data)
    );

    always_comb begin
        case (exmem.rdsrc)
            RD_ALU:  wb_data = exmem.res;
            RD_MEM:  wb_data = load_data;
            RD_PC4:  wb_data = exmem.pc4;
            default: wb_data = 32'd0;
        endcase
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            memwb <= '0;
        end else begin
            memwb.wdata  <= wb_data;
            memwb.rd     <= exmem.rd;
            memwb.regwe  <= exmem.regwe;
            memwb.ebreak <= exmem.ebreak;
        end
    end

    assign ebreak = memwb.ebreak;

endmodule
