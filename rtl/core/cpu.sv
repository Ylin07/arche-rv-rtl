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
    // Pipeline registers
    ifid_t ifid;
    idex_t idex;
    exmem_t exmem;
    memwb_t memwb;

    // Hazard control signals
    logic stall;
    logic redirect;
    logic [31:0] target_pc;

    // ------------------------------------------------------------
    // IF: Instruction Fetch
    // ------------------------------------------------------------
    logic [31:0] pc;
    logic [31:0] pc4;

    assign imem_addr = pc;
    assign pc4       = pc + 32'd4;

    always_ff @(posedge clk) begin
        if (rst) begin
            pc   <= RESET_PC;
            ifid <= '0;
        end else if (redirect) begin
            pc   <= target_pc;
            ifid <= '0;
        end else if (!stall) begin
            pc        <= pc4;
            ifid.pc   <= pc;
            ifid.pc4  <= pc4;
            ifid.inst <= imem_data;
        end
    end

    // ------------------------------------------------------------
    // ID: Decode & Register Read
    // ------------------------------------------------------------
    logic  [ 4:0] rs1;
    logic  [ 4:0] rs2;
    logic  [ 4:0] rd;
    logic  [ 2:0] funct3;
    logic  [31:0] imm;
    ctrl_t        ctrl;

    decode u_decode (
        .inst  (ifid.inst),
        .rs1   (rs1),
        .rs2   (rs2),
        .rd    (rd),
        .funct3(funct3),
        .imm   (imm),
        .ctrl  (ctrl)
    );

    // Load-use hazard: stall 1 cycle and insert bubble into ID/EX
    assign stall = idex.ctrl.load && idex.rd != 5'd0 && (idex.rd == rs1 || idex.rd == rs2);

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

    // WB -> ID bypass (same-cycle write and read of the same register)
    logic [31:0] id_rdata1;
    logic [31:0] id_rdata2;

    always_comb begin
        if (memwb.regwe && memwb.rd != 5'd0 && memwb.rd == rs1) begin
            id_rdata1 = memwb.wdata;
        end else begin
            id_rdata1 = rdata1;
        end

        if (memwb.regwe && memwb.rd != 5'd0 && memwb.rd == rs2) begin
            id_rdata2 = memwb.wdata;
        end else begin
            id_rdata2 = rdata2;
        end
    end

    always_ff @(posedge clk) begin
        if (rst || redirect || stall) begin
            idex <= '0;
        end else begin
            idex.pc     <= ifid.pc;
            idex.pc4    <= ifid.pc4;
            idex.rdata1 <= id_rdata1;
            idex.rdata2 <= id_rdata2;
            idex.imm    <= imm;
            idex.rs1    <= rs1;
            idex.rs2    <= rs2;
            idex.rd     <= rd;
            idex.funct3 <= funct3;
            idex.ctrl   <= ctrl;
        end
    end

    // ------------------------------------------------------------
    // EX: Forwarding, Execute & Branch Resolve
    // ------------------------------------------------------------
    logic [31:0] mem_fwd_data;
    logic [31:0] ex_rdata1;
    logic [31:0] ex_rdata2;

    always_comb begin
        if (exmem.rdsrc == RD_PC4) begin
            mem_fwd_data = exmem.pc4;
        end else begin
            mem_fwd_data = exmem.res;
        end
    end

    always_comb begin
        if (exmem.regwe && !exmem.load && exmem.rd != 5'd0 && exmem.rd == idex.rs1) begin
            ex_rdata1 = mem_fwd_data;
        end else if (memwb.regwe && memwb.rd != 5'd0 && memwb.rd == idex.rs1) begin
            ex_rdata1 = memwb.wdata;
        end else begin
            ex_rdata1 = idex.rdata1;
        end

        if (exmem.regwe && !exmem.load && exmem.rd != 5'd0 && exmem.rd == idex.rs2) begin
            ex_rdata2 = mem_fwd_data;
        end else if (memwb.regwe && memwb.rd != 5'd0 && memwb.rd == idex.rs2) begin
            ex_rdata2 = memwb.wdata;
        end else begin
            ex_rdata2 = idex.rdata2;
        end
    end

    logic [31:0] alu_a;
    logic [31:0] alu_b;
    logic [31:0] alu_res;

    always_comb begin
        if (idex.ctrl.usepc) begin
            alu_a = idex.pc;
        end else begin
            alu_a = ex_rdata1;
        end

        if (idex.ctrl.useimm) begin
            alu_b = idex.imm;
        end else begin
            alu_b = ex_rdata2;
        end
    end

    alu u_alu (
        .a     (alu_a),
        .b     (alu_b),
        .op    (idex.ctrl.aluop),
        .result(alu_res)
    );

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

    assign redirect = idex.ctrl.jalr || idex.ctrl.jal || (idex.ctrl.branch && taken);
    always_comb begin
        if (idex.ctrl.jalr) begin
            target_pc = {alu_res[31:1], 1'b0};
        end else begin
            target_pc = alu_res;
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            exmem <= '0;
        end else begin
            exmem.pc4    <= idex.pc4;
            exmem.res    <= alu_res;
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

    assign dmem_addr = exmem.res;
    assign dmem_re   = exmem.load;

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

    // ------------------------------------------------------------
    // WB: Writeback (drives regfile write port in ID)
    // ------------------------------------------------------------
    assign ebreak = memwb.ebreak;

endmodule
