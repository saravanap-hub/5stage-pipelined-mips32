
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
