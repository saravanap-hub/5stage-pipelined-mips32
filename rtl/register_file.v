module register_file (
    input  wire        clk,
    input  wire        reset,
    input  wire [4:0]  read_reg1,
    input  wire [4:0]  read_reg2,
    input  wire [4:0]  write_reg,
    input  wire [31:0] write_data,
    input  wire        reg_write,
    output wire [31:0] read_data1,
    output wire [31:0] read_data2
);
    reg [31:0] regs [0:31];
    integer i;

    wire wr_en = reg_write && (write_reg != 5'd0);

    assign read_data1 = (read_reg1 == 5'd0)                    ? 32'b0      : //Are we reading register zero? Return zero.
                        (wr_en && write_reg == read_reg1)       ? write_data ://Are we writing to the same register we are reading? Return write_data directly.
                                                                  regs[read_reg1]; // Otherwise, return the value in the register file.
    assign read_data2 = (read_reg2 == 5'd0)                    ? 32'b0      :
                        (wr_en && write_reg == read_reg2)       ? write_data :
                                                                  regs[read_reg2];

    always @(posedge clk) begin
        if (reset) begin
            for (i = 0; i < 32; i = i + 1) regs[i] <= 32'b0;
        end else if (wr_en) begin
            regs[write_reg] <= write_data;
        end
    end
endmodule