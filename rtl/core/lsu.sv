module lsu (
    input  logic [ 1:0] offset,
    input  logic [ 2:0] funct3,
    input  logic        store,
    input  logic [31:0] wdata,
    input  logic [31:0] mem_rdata,
    output logic [ 3:0] mem_wstrb,
    output logic [31:0] mem_wdata,
    output logic [31:0] rdata
);
    // Store
    logic [3:0] mask;
    always_comb begin
        case (funct3[1:0])
            2'b00:   mask = 4'b0001 << offset;  // SB
            2'b01:   mask = 4'b0011 << offset;  // SH
            2'b10:   mask = 4'b1111;  // SW
            default: mask = 4'b0000;
        endcase
    end

    assign mem_wstrb = store ? mask : 4'b0000;
    assign mem_wdata = wdata << {offset, 3'b000};

    // Load
    logic [31:0] shifted;
    assign shifted = mem_rdata >> {offset, 3'b000};

    always_comb begin
        case (funct3)
            3'b000:  rdata = {{24{shifted[7]}}, shifted[7:0]};  // LB
            3'b001:  rdata = {{16{shifted[15]}}, shifted[15:0]};  // LH
            3'b010:  rdata = shifted;  // LW
            3'b100:  rdata = {24'd0, shifted[7:0]};  // LBU
            3'b101:  rdata = {16'd0, shifted[15:0]};  // LHU
            default: rdata = 32'd0;
        endcase
    end
endmodule
