package rv;

    // RV32I opcodes (inst[6:0])
    typedef enum logic [6:0] {
        OP_LUI    = 7'b0110111,
        OP_AUIPC  = 7'b0010111,
        OP_JAL    = 7'b1101111,
        OP_JALR   = 7'b1100111,
        OP_BRANCH = 7'b1100011,
        OP_LOAD   = 7'b0000011,
        OP_STORE  = 7'b0100011,
        OP_IMM    = 7'b0010011,
        OP_REG    = 7'b0110011,
        OP_FENCE  = 7'b0001111,
        OP_SYS    = 7'b1110011
    } opcode_t;

    // ALU op encoding: {funct7[5], funct3}
    typedef enum logic [3:0] {
        ALU_ADD  = 4'b0_000,
        ALU_SUB  = 4'b1_000,
        ALU_SLL  = 4'b0_001,
        ALU_SLT  = 4'b0_010,
        ALU_SLTU = 4'b0_011,
        ALU_XOR  = 4'b0_100,
        ALU_SRL  = 4'b0_101,
        ALU_SRA  = 4'b1_101,
        ALU_OR   = 4'b0_110,
        ALU_AND  = 4'b0_111,
        ALU_PASS = 4'b1_111
    } aluop_t;

    // Register writeback source
    typedef enum logic [1:0] {
        RD_ALU = 2'b00,
        RD_MEM = 2'b01,
        RD_PC4 = 2'b11
    } rdsrc_t;

    // Decoded control signals 
    typedef struct packed {
        aluop_t aluop;
        rdsrc_t rdsrc;
        logic   usepc;
        logic   useimm;
        logic   regwe;
        logic   load;
        logic   store;
        logic   branch;
        logic   jal;
        logic   jalr;
        logic   ebreak;
    } ctrl_t;

    // Pipeline stage registers
    typedef struct packed {
        logic [31:0] pc;
        logic [31:0] pc4;
        logic [31:0] inst;
    } ifid_t;

    typedef struct packed {
        logic [31:0] pc;
        logic [31:0] pc4;
        logic [31:0] rdata1;
        logic [31:0] rdata2;
        logic [31:0] imm;
        logic [4:0]  rs1;
        logic [4:0]  rs2;
        logic [4:0]  rd;
        logic [2:0]  funct3;
        ctrl_t       ctrl;
    } idex_t;

    typedef struct packed {
        logic [31:0] pc4;
        logic [31:0] res;
        logic [31:0] wdata;
        logic [4:0]  rd;
        logic [2:0]  funct3;
        rdsrc_t      rdsrc;
        logic        regwe;
        logic        load;
        logic        store;
        logic        ebreak;
    } exmem_t;

    typedef struct packed {
        logic [31:0] wdata;
        logic [4:0]  rd;
        logic        regwe;
        logic        ebreak;
    } memwb_t;

endpackage
