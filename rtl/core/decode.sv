module decode
    import rv::*;
(
    input  logic  [31:0] inst,
    output logic  [ 4:0] rs1,
    output logic  [ 4:0] rs2,
    output logic  [ 4:0] rd,
    output logic  [ 2:0] funct3,
    output logic  [31:0] imm,
    output logic         users1,
    output logic         users2,
    output ctrl_t        ctrl
);
    opcode_t opcode;
    logic    alt;

    assign opcode = opcode_t'(inst[6:0]);
    assign rd     = inst[11:7];
    assign funct3 = inst[14:12];
    assign rs1    = inst[19:15];
    assign rs2    = inst[24:20];
    assign alt    = inst[30];

    // Sign-extended immediates for all 5 RV32I formats
    logic [31:0] immi, imms, immb, immu, immj;
    assign immi = {{20{inst[31]}}, inst[31:20]};
    assign imms = {{20{inst[31]}}, inst[31:25], inst[11:7]};
    assign immb = {{19{inst[31]}}, inst[31], inst[7], inst[30:25], inst[11:8], 1'b0};
    assign immu = {inst[31:12], 12'd0};
    assign immj = {{11{inst[31]}}, inst[31], inst[19:12], inst[20], inst[30:21], 1'b0};

    always_comb begin
        case (opcode)
            OP_STORE:         imm = imms;
            OP_BRANCH:        imm = immb;
            OP_LUI, OP_AUIPC: imm = immu;
            OP_JAL:           imm = immj;
            default:          imm = immi;
        endcase
    end

    // Instruction class flags
    logic lui, auipc, jal, jalr, branch, load, store, opimm, opreg, opsys;
    assign lui = (opcode == OP_LUI);
    assign auipc = (opcode == OP_AUIPC);
    assign jal = (opcode == OP_JAL);
    assign jalr = (opcode == OP_JALR);
    assign branch = (opcode == OP_BRANCH);
    assign load = (opcode == OP_LOAD);
    assign store = (opcode == OP_STORE);
    assign opimm = (opcode == OP_IMM);
    assign opreg = (opcode == OP_REG);
    assign opsys = (opcode == OP_SYS);

    // Source register usage 
    assign users1 = jalr | branch | load | store | opimm | opreg;
    assign users2 = branch | store | opreg;

    // Control equations
    assign ctrl.usepc = auipc | jal | branch;
    assign ctrl.useimm = ~opreg;
    assign ctrl.regwe = lui | auipc | jal | jalr | load | opimm | opreg;
    assign ctrl.load = load;
    assign ctrl.store = store;
    assign ctrl.branch = branch;
    assign ctrl.jal = jal;
    assign ctrl.jalr = jalr;
    assign ctrl.muldiv = opreg && (inst[31:25] == 7'b0000001);
    assign ctrl.ebreak = opsys && (inst == 32'h0010_0073);

    always_comb begin
        ctrl.rdsrc = RD_ALU;
        if (load) ctrl.rdsrc = RD_MEM;
        else if (jal || jalr) ctrl.rdsrc = RD_PC4;
    end

    always_comb begin
        ctrl.aluop = ALU_ADD;
        if (lui) ctrl.aluop = ALU_PASS;
        else if (opreg) ctrl.aluop = aluop_t'({alt, funct3});
        else if (opimm) ctrl.aluop = aluop_t'({(funct3 == 3'b101) & alt, funct3});
    end
endmodule
