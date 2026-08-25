
module mips_top (
    
    input wire clk,
    input wire reset
);
 
    reg  [31:0] PC;
 
    wire        id_is_jtype     = (IF_ID_IR[31:26] == 6'b000010) || (IF_ID_IR[31:26] == 6'b000011);
    wire [31:0] id_jump_target  = {IF_ID_NPC[31:26], IF_ID_IR[25:0]};
 

    wire branch_taken_now =
        EX_MEM_Branch && ((EX_MEM_BranchType == 1'b0 &&  EX_MEM_Zero) || (EX_MEM_BranchType == 1'b1 && !EX_MEM_Zero));    // BNE, not equal
 
    wire [31:0] fetch_addr_j;
    mux2 #(.WIDTH(32)) fetch_mux_jump (
        .in0 (PC),
        .in1 (id_jump_target),
        .sel (id_is_jtype),
        .out (fetch_addr_j)
    );
 
    wire [31:0] fetch_addr;
    mux2 #(.WIDTH(32)) fetch_mux_branch (
        .in0 (fetch_addr_j),
        .in1 (EX_MEM_BranchTarget),
        .sel (branch_taken_now),
        .out (fetch_addr)
    );
 
    always @(posedge clk) begin
        if (reset)
            PC <= 32'b0;
        else
            PC <= fetch_addr + 1;
    end




    wire [31:0] if_instr;            // IF stage 
    instr_mem imem (
        .addr  (fetch_addr),
        .instr (if_instr)
    );
 
    wire [31:0] IF_ID_IR, IF_ID_NPC;
    if_id_reg IF_ID (
        .clk      (clk),
        .reset    (reset),
        .stall    (1'b0),    //no stall yet
        .if_instr (if_instr),
        .if_npc   (fetch_addr + 1),
        .IF_ID_IR (IF_ID_IR),
        .IF_ID_NPC(IF_ID_NPC)
    );
 
    wire [4:0] id_rs     = IF_ID_IR[25:21];    //ID stage
    wire [4:0] id_rt     = IF_ID_IR[20:16];
    wire [4:0] id_rd     = IF_ID_IR[15:11];
    wire [5:0] id_funct  = IF_ID_IR[5:0];
 
    wire [31:0] id_imm_ext;

    sign_extend imm_ext (
        .in  (IF_ID_IR[15:0]),
        .out (id_imm_ext)
    );
 
    wire        id_reg_write, id_alu_src, id_mem_read, id_mem_write,
                id_mem_to_reg, id_branch, id_branch_type, id_jump, id_link;
    wire [1:0]  id_reg_dst;
    wire [2:0]  id_alu_op;
 
    control_unit ctrl (
        .opcode      (IF_ID_IR[31:26]),
        .reg_write   (id_reg_write),
        .reg_dst     (id_reg_dst),
        .alu_src     (id_alu_src),
        .mem_read    (id_mem_read),
        .mem_write   (id_mem_write),
        .mem_to_reg  (id_mem_to_reg),
        .branch      (id_branch),
        .branch_type (id_branch_type),
        .jump        (id_jump),
        .link        (id_link),
        .alu_op      (id_alu_op)
    );
 
    wire [31:0] id_read_data1, id_read_data2;

    register_file rf (
        .clk        (clk),
        .reset      (reset),
        .read_reg1  (id_rs),
        .read_reg2  (id_rt),
        .write_reg  (MEM_WB_WriteReg),
        .write_data (wb_write_data),
        .reg_write  (MEM_WB_RegWrite),
        .read_data1 (id_read_data1),
        .read_data2 (id_read_data2)
    );
 
    // Destination register select: 00 = rt, 01 = rd, 10 = $31 (JAL).
    wire [4:0] id_write_reg_low;

    mux2 #(.WIDTH(5)) regdst_mux0 (
        .in0 (id_rt),
        .in1 (id_rd),
        .sel (id_reg_dst[0]),
        .out (id_write_reg_low)
    );
 
    wire [4:0] id_write_reg;
    mux2 #(.WIDTH(5)) regdst_mux1 (
        .in0 (id_write_reg_low),
        .in1 (5'd31),
        .sel (id_reg_dst[1]),
        .out (id_write_reg)
    );

    // ID/EX pipeline register
    wire [31:0] ID_EX_IR, ID_EX_NPC, ID_EX_A, ID_EX_B, ID_EX_Imm;
    wire [4:0]  ID_EX_WriteReg;
    wire        ID_EX_RegWrite, ID_EX_ALUSrc, ID_EX_MemRead, ID_EX_MemWrite,
                ID_EX_MemtoReg, ID_EX_Branch, ID_EX_BranchType, ID_EX_Link;
    wire [2:0]  ID_EX_ALUOp;
    wire [5:0]  ID_EX_Funct;
 
    id_ex_reg ID_EX (

        .clk (clk), .reset(reset), .flush(flush_id_ex),
        .id_ir(IF_ID_IR), .id_npc(IF_ID_NPC),
        .id_a(id_read_data1), .id_b(id_read_data2), .id_imm(id_imm_ext),
        .id_write_reg(id_write_reg),
        .id_reg_write(id_reg_write), .id_alu_src(id_alu_src),
        .id_mem_read(id_mem_read), .id_mem_write(id_mem_write),
        .id_mem_to_reg(id_mem_to_reg),
        .id_branch(id_branch), .id_branch_type(id_branch_type),
        .id_link(id_link), .id_alu_op(id_alu_op), .id_funct(id_funct),
        .ID_EX_IR(ID_EX_IR), .ID_EX_NPC(ID_EX_NPC),
        .ID_EX_A(ID_EX_A), .ID_EX_B(ID_EX_B), .ID_EX_Imm(ID_EX_Imm),
        .ID_EX_WriteReg(ID_EX_WriteReg),
        .ID_EX_RegWrite(ID_EX_RegWrite), .ID_EX_ALUSrc(ID_EX_ALUSrc),
        .ID_EX_MemRead(ID_EX_MemRead), .ID_EX_MemWrite(ID_EX_MemWrite),
        .ID_EX_MemtoReg(ID_EX_MemtoReg),
        .ID_EX_Branch(ID_EX_Branch), .ID_EX_BranchType(ID_EX_BranchType),
        .ID_EX_Link(ID_EX_Link), .ID_EX_ALUOp(ID_EX_ALUOp), .ID_EX_Funct(ID_EX_Funct)
    );
 
    
    // EX stage
    
    wire [31:0] ex_alu_b;
    mux2 #(.WIDTH(32)) alusrc_mux (
        .in0 (ID_EX_B),
        .in1 (ID_EX_Imm),
        .sel (ID_EX_ALUSrc),
        .out (ex_alu_b)
    );

    wire [3:0]  ex_alu_ctrl;

    alu_control actrl (
        .alu_op   (ID_EX_ALUOp),
        .funct    (ID_EX_Funct),
        .alu_ctrl (ex_alu_ctrl)
    );
 
    wire [31:0] ex_alu_result;
    wire        ex_zero;

    alu ex_alu (
        .a        (ID_EX_A),
        .b        (ex_alu_b),
        .alu_ctrl (ex_alu_ctrl),
        .result   (ex_alu_result),
        .zero     (ex_zero)
    );
 
    
    wire [31:0] ex_branch_target = ID_EX_NPC + ID_EX_Imm;
 
   
    wire [31:0] ex_result;
    mux2 #(.WIDTH(32)) jal_result_mux (
        .in0 (ex_alu_result),   
        .in1 (ID_EX_NPC),
        .sel (ID_EX_Link),
        .out (ex_result)
    );

    wire flush_ex_mem = branch_taken_now;
 
    

    // EX/MEM pipeline register
   
    wire [31:0] EX_MEM_IR, EX_MEM_ALUOut, EX_MEM_B, EX_MEM_BranchTarget;
    wire [4:0]  EX_MEM_WriteReg;
    wire        EX_MEM_Zero, EX_MEM_RegWrite, EX_MEM_MemRead, EX_MEM_MemWrite,
                EX_MEM_MemtoReg, EX_MEM_Branch, EX_MEM_BranchType;
 
    ex_mem_reg EX_MEM (
        .clk(clk), .reset(reset), .flush(flush_ex_mem),
        .ex_ir(ID_EX_IR), .ex_alu_out(ex_result), .ex_b(ID_EX_B),
        .ex_write_reg(ID_EX_WriteReg), .ex_zero(ex_zero),
        .ex_branch_target(ex_branch_target),
        .ex_reg_write(ID_EX_RegWrite), .ex_mem_read(ID_EX_MemRead),
        .ex_mem_write(ID_EX_MemWrite), .ex_mem_to_reg(ID_EX_MemtoReg),
        .ex_branch(ID_EX_Branch), .ex_branch_type(ID_EX_BranchType),
        .EX_MEM_IR(EX_MEM_IR), .EX_MEM_ALUOut(EX_MEM_ALUOut), .EX_MEM_B(EX_MEM_B),
        .EX_MEM_WriteReg(EX_MEM_WriteReg), .EX_MEM_Zero(EX_MEM_Zero),
        .EX_MEM_BranchTarget(EX_MEM_BranchTarget),
        .EX_MEM_RegWrite(EX_MEM_RegWrite), .EX_MEM_MemRead(EX_MEM_MemRead),
        .EX_MEM_MemWrite(EX_MEM_MemWrite), .EX_MEM_MemtoReg(EX_MEM_MemtoReg),
        .EX_MEM_Branch(EX_MEM_Branch), .EX_MEM_BranchType(EX_MEM_BranchType)
    );
 
    
    
    wire [31:0] mem_read_data; // MEM stage
    data_mem dmem (
        .clk        (clk),
        .addr       (EX_MEM_ALUOut),
        .write_data (EX_MEM_B),
        .mem_read   (EX_MEM_MemRead),
        .mem_write  (EX_MEM_MemWrite),
        .read_data  (mem_read_data)
    );
 
  
    // MEM/WB pipeline register
    wire [31:0] MEM_WB_IR, MEM_WB_ALUOut, MEM_WB_LMD;
    wire [4:0]  MEM_WB_WriteReg;
    wire        MEM_WB_RegWrite, MEM_WB_MemtoReg;
 
    mem_wb_reg MEM_WB (
        .clk(clk), .reset(reset),
        .mem_ir(EX_MEM_IR), .mem_alu_out(EX_MEM_ALUOut),
        .mem_read_data(mem_read_data), .mem_write_reg(EX_MEM_WriteReg),
        .mem_reg_write(EX_MEM_RegWrite), .mem_to_reg_in(EX_MEM_MemtoReg),
        .MEM_WB_IR(MEM_WB_IR), .MEM_WB_ALUOut(MEM_WB_ALUOut),
        .MEM_WB_LMD(MEM_WB_LMD), .MEM_WB_WriteReg(MEM_WB_WriteReg),
        .MEM_WB_RegWrite(MEM_WB_RegWrite), .MEM_WB_MemtoReg(MEM_WB_MemtoReg)
    );
 

   
    wire [31:0] wb_write_data;  // WB stage 

    mux2 #(.WIDTH(32)) memtoreg_mux (
        .in0 (MEM_WB_ALUOut),
        .in1 (MEM_WB_LMD),
        .sel (MEM_WB_MemtoReg),
        .out (wb_write_data)
    );
 
endmodule
 
