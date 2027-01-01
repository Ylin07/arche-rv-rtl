module branch (
    input  logic [ 2:0] funct3,
    input  logic [31:0] pc,
    input  logic [31:0] imm,
    input  logic [31:0] rdata1,
    input  logic [31:0] rdata2,
    input  logic [31:1] jalr_target,
    input  logic        is_branch,
    input  logic        is_jal,
    input  logic        is_jalr,
    input  logic        hold,
    output logic        redirect,
    output logic [31:0] target_pc
);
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

    logic [31:0] pc_imm;
    assign pc_imm   = pc + imm;

    assign redirect = !hold && (is_jalr || is_jal || (is_branch && taken));

    always_comb begin
        target_pc = pc_imm;
        if (is_jalr) target_pc = {jalr_target, 1'b0};
    end
endmodule
