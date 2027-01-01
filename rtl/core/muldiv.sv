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
    // Multiply (maps to DSP48E1)
    logic is_mul;
    assign is_mul = ~funct3[2];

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

    logic [31:0] mul_res;
    always_comb begin
        mul_res = prod[63:32];
        if (funct3 == 3'b000) mul_res = prod[31:0];
    end

    logic        done;

    // Divide / Remainder (64-bit rq + CLZ skip + 1-cycle fast path)
    logic        running;
    logic [ 5:0] count;
    logic [63:0] rq;
    logic [31:0] divisor;
    logic        is_rem;
    logic        neg_res;

    logic        is_signed;
    assign is_signed = ~funct3[0];

    logic [31:0] abs_a;
    logic [31:0] abs_b;
    always_comb begin
        abs_a = a;
        abs_b = b;
        if (is_signed && a[31]) abs_a = -a;
        if (is_signed && b[31]) abs_b = -b;
    end

    logic fast_div;
    assign fast_div = (b == 32'd0) || (abs_a < abs_b);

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
            running <= 1'b0;
            count   <= 6'd0;
            rq      <= 64'd0;
            divisor <= 32'd0;
            is_rem  <= 1'b0;
            neg_res <= 1'b0;
            done    <= 1'b0;
        end else if (start && !is_mul && !running && !done) begin
            running <= 1'b1;
            is_rem  <= funct3[1];
            divisor <= abs_b;

            if (fast_div) begin
                count   <= 6'd0;
                neg_res <= 1'b0;
                done    <= 1'b0;
                rq      <= {a, 32'd0};
                if (b == 32'd0) rq <= {a, 32'hffff_ffff};
            end else begin
                count   <= 6'd32 - clz_a;
                neg_res <= is_signed && (funct3[1] ? a[31] : (a[31] ^ b[31]));
                rq      <= {32'd0, abs_a << clz_a[4:0]};
            end
        end else if (running) begin
            if (count != 6'd0) begin
                count <= count - 6'd1;
                if (!rem_sub[32]) rq <= {rem_sub[31:0], rq[30:0], 1'b1};
                else rq <= {rq[62:0], 1'b0};
            end
            if (count <= 6'd1) begin
                running <= 1'b0;
                done    <= 1'b1;
            end
        end else begin
            done <= 1'b0;
        end
    end

    logic [31:0] div_res;
    always_comb begin
        div_res = rq[31:0];
        if (is_rem) div_res = rq[63:32];
        if (neg_res) div_res = -div_res;
    end

    assign busy = (start && !is_mul && !done) || running;

    always_comb begin
        result = mul_res;
        if (!is_mul) result = div_res;
    end
endmodule
