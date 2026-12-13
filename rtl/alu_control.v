module alu_control (
    input  wire [3:0] alu_op,
    input  wire [5:0] funct,
    output reg  [3:0] alu_ctrl
);
    // alu_op classes (from control_unit)
    localparam OP_ADD = 4'b0000, OP_RTYPE = 4'b0001, OP_AND = 4'b0010,
               OP_OR  = 4'b0011, OP_XOR   = 4'b0100, OP_SLT = 4'b0101,
               OP_SLTU= 4'b0110, OP_LUI   = 4'b0111, OP_MUL = 4'b1000;

    // alu.v control codes
    localparam C_AND  = 4'b0000, C_OR   = 4'b0001, C_ADD  = 4'b0010,
               C_XOR  = 4'b0011, C_NOR  = 4'b0100, C_SLL  = 4'b0101,
               C_SUB  = 4'b0110, C_SLT  = 4'b0111, C_SLTU = 4'b1000,
               C_SRL  = 4'b1001, C_SRA  = 4'b1010, C_SLLV = 4'b1011,
               C_SRLV = 4'b1100, C_SRAV = 4'b1101, C_LUI  = 4'b1110,
               C_MUL  = 4'b1111;

    always @(*) begin
        case (alu_op)
            OP_ADD : alu_ctrl = C_ADD;
            OP_AND : alu_ctrl = C_AND;
            OP_OR  : alu_ctrl = C_OR;
            OP_XOR : alu_ctrl = C_XOR;
            OP_SLT : alu_ctrl = C_SLT;
            OP_SLTU: alu_ctrl = C_SLTU;
            OP_LUI : alu_ctrl = C_LUI;
            OP_MUL : alu_ctrl = C_MUL;
            OP_RTYPE: case (funct)
                6'b000000: alu_ctrl = C_SLL;
                6'b000010: alu_ctrl = C_SRL;
                6'b000011: alu_ctrl = C_SRA;
                6'b000100: alu_ctrl = C_SLLV;
                6'b000110: alu_ctrl = C_SRLV;
                6'b000111: alu_ctrl = C_SRAV;
                6'b100000, 6'b100001: alu_ctrl = C_ADD;  // ADD, ADDU
                6'b100010, 6'b100011: alu_ctrl = C_SUB;  // SUB, SUBU
                6'b100100: alu_ctrl = C_AND;
                6'b100101: alu_ctrl = C_OR;
                6'b100110: alu_ctrl = C_XOR;
                6'b100111: alu_ctrl = C_NOR;
                6'b101010: alu_ctrl = C_SLT;
                6'b101011: alu_ctrl = C_SLTU;
                default  : alu_ctrl = C_ADD;             // JR/JALR/BREAK: result unused
            endcase
            default: alu_ctrl = C_ADD;
        endcase
    end
endmodule