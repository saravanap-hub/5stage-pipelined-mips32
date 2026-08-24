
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
