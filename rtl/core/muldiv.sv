module muldiv (
    input  logic [ 2:0] funct3,
    input  logic [31:0] a,
    input  logic [31:0] b,
    output logic [31:0] result
);
    // Multiply (maps to DSP48E1)
    logic signed [32:0] ma;
    logic signed [32:0] mb;
    logic signed [63:0] prod;

    always_comb begin
        ma = {1'b0, a};
        mb = {1'b0, b};
        if (funct3 == 3'b001) begin
            ma = {a[31], a};
            mb = {b[31], b};
        end else if (funct3 == 3'b010) begin
            ma = {a[31], a};
        end
        prod = 64'(ma * mb);
    end

    always_comb begin
        result = prod[63:32];
        if (funct3 == 3'b000) result = prod[31:0];
    end
endmodule
