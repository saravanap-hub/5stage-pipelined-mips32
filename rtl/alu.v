module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [4:0]  shamt, // shift amount comes in separately (shamt for SLL/SRL/SRA); the *V variants
                              // take it from the low 5 bits of operand a (rs), as MIPS specifies.
                              // For all shifts the value being shifted is b (rt).
    input  wire [3:0]  alu_ctrl,
    output reg  [31:0] result
);
    localparam ALU_AND  = 4'b0000, ALU_OR   = 4'b0001, ALU_ADD  = 4'b0010,
               ALU_XOR  = 4'b0011, ALU_NOR  = 4'b0100, ALU_SLL  = 4'b0101,
               ALU_SUB  = 4'b0110, ALU_SLT  = 4'b0111, ALU_SLTU = 4'b1000,
               ALU_SRL  = 4'b1001, ALU_SRA  = 4'b1010, ALU_SLLV = 4'b1011,
               ALU_SRLV = 4'b1100, ALU_SRAV = 4'b1101, ALU_LUI  = 4'b1110,
               ALU_MUL  = 4'b1111;

    wire signed [31:0] sa = a;
    wire signed [31:0] sb = b;

    always @(*) begin
        case (alu_ctrl)
            ALU_AND : result = a & b;
            ALU_OR  : result = a | b;
            ALU_ADD : result = a + b;
            ALU_XOR : result = a ^ b;
            ALU_NOR : result = ~(a | b);
            ALU_SLL : result = b << shamt;
            ALU_SUB : result = a - b;
            ALU_SLT : result = (sa < sb) ? 32'd1 : 32'd0;
            ALU_SLTU: result = (a < b)   ? 32'd1 : 32'd0;
            ALU_SRL : result = b >> shamt;
            ALU_SRA : result = sb >>> shamt;
            ALU_SLLV: result = b << a[4:0];
            ALU_SRLV: result = b >> a[4:0];
            ALU_SRAV: result = sb >>> a[4:0];
            ALU_LUI : result = {b[15:0], 16'b0};
            ALU_MUL : result = a * b;            // low 32 bits of the product
            default : result = 32'b0;
        endcase
    end
endmodule