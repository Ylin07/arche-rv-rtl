module muldiv (
    input  logic        clk,
    input  logic        rst,
    input  logic        start,
    input  logic [ 2:0] funct3,
    input  logic [31:0] a,
    input  logic [31:0] b,
    output logic        busy,
    output logic [31:0] result
);
    logic is_mul;
    logic is_signed;
    assign is_mul    = ~funct3[2];
    assign is_signed = ~funct3[0];

    // Multiply 
    logic signed [32:0] ma_q;
    logic signed [32:0] mb_q;
    logic signed [63:0] prod;
    assign prod = 64'(ma_q * mb_q);

    // Divide / Remainder (64-bit rq + CLZ skip + 1-cycle fast path)
    logic [ 5:0] count;
    logic [63:0] rq;
    logic [31:0] divisor;
    logic        neg_res;
    logic        done;

    logic [31:0] abs_a;
    logic [31:0] abs_b;
    always_comb begin
        abs_a = a;
        abs_b = b;
        if (is_signed && a[31]) abs_a = -a;
        if (is_signed && b[31]) abs_b = -b;
    end

    logic [5:0] clz_a;
    always_comb begin
        clz_a = 6'd32;
        for (int i = 0; i < 32; i++) begin
            if (abs_a[i]) clz_a = 6'(31 - i);
        end
    end

    logic [32:0] rem_sub;
    assign rem_sub = rq[63:31] - {1'b0, divisor};

    always_ff @(posedge clk) begin
        if (rst) begin
            ma_q    <= 33'sd0;
            mb_q    <= 33'sd0;
            count   <= 6'd0;
            rq      <= 64'd0;
            divisor <= 32'd0;
            neg_res <= 1'b0;
            done    <= 1'b0;
        end else if (start && (count == 6'd0) && !done) begin
            if (is_mul) begin
                ma_q <= signed'({(funct3[0] ^ funct3[1]) & a[31], a});
                mb_q <= signed'({(funct3 == 3'b001) & b[31], b});
                done <= 1'b1;
            end else if ((b == 32'd0) || (abs_a < abs_b)) begin
                neg_res <= 1'b0;
                done    <= 1'b1;
                rq      <= {a, 32'd0};
                if (b == 32'd0) rq <= {a, 32'hffff_ffff};
            end else begin
                divisor <= abs_b;
                count   <= 6'd32 - clz_a;
                neg_res <= is_signed && (a[31] ^ (~funct3[1] & b[31]));
                rq      <= {32'd0, abs_a << clz_a[4:0]};
            end
        end else if (count != 6'd0) begin
            count <= count - 6'd1;
            if (!rem_sub[32]) rq <= {rem_sub[31:0], rq[30:0], 1'b1};
            else rq <= {rq[62:0], 1'b0};
            if (count == 6'd1) done <= 1'b1;
        end else begin
            done <= 1'b0;
        end
    end

    assign busy = (start && !done) || (count != 6'd0);

    always_comb begin
        if (is_mul) begin
            result = prod[63:32];
            if (funct3 == 3'b000) result = prod[31:0];
        end else begin
            result = rq[31:0];
            if (funct3[1]) result = rq[63:32];
            if (neg_res) result = -result;
        end
    end
endmodule
