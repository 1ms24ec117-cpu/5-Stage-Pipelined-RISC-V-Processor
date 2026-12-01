// Code your design here

module alu (
    input  [31:0] A,
    input  [31:0] B,
    input  [2:0] ALUControl,
    output reg [31:0] Result,
    output Zero
);

    always @(*) begin
        case (ALUControl)

            3'b000: Result = A + B;  // ADD

            3'b001: Result = A - B;  // SUB

            3'b010: Result = A & B;  // AND

            3'b011: Result = A | B;  // OR

            default: Result = 32'b0;

        endcase
    end

    assign Zero = (Result == 32'b0);

endmodule


module register_file (

    input clk,
    input RegWrite,

    input [4:0] rs1,
    input [4:0] rs2,
    input [4:0] rd,

    input [31:0] WriteData,

    output [31:0] ReadData1,
    output [31:0] ReadData2

);

    // 32 registers, each 32 bits
    reg [31:0] registers [0:31];

    integer i;

    // Initialize all registers to zero
    initial begin
        for(i = 0; i < 32; i = i + 1)
            registers[i] = 32'b0;
    end

    // Write operation
    always @(posedge clk) begin
        if (RegWrite && rd != 0)
            registers[rd] <= WriteData;

        // x0 is always zero
        registers[0] <= 32'b0;
    end

    // Read operation
    assign ReadData1 = (rs1 == 0) ? 32'b0 : registers[rs1];
    assign ReadData2 = (rs2 == 0) ? 32'b0 : registers[rs2];

endmodule

module immediate_generator (

    input [31:0] instruction,
    output reg [31:0] ImmExt

);

    wire [6:0] opcode;

    assign opcode = instruction[6:0];

    always @(*) begin

        case (opcode)

            // I-type: ADDI, LW
            7'b0010011,
            7'b0000011:
                ImmExt = {{20{instruction[31]}},
                           instruction[31:20]};

            // S-type: SW
            7'b0100011:
                ImmExt = {{20{instruction[31]}},
                           instruction[31:25],
                           instruction[11:7]};

            // B-type: BEQ
            7'b1100011:
                ImmExt = {{19{instruction[31]}},
                           instruction[31],
                           instruction[7],
                           instruction[30:25],
                           instruction[11:8],
                           1'b0};

            default:
                ImmExt = 32'b0;

        endcase

    end

endmodule

module control_unit (

    input [31:0] instruction,

    output reg RegWrite,
    output reg ALUSrc,
    output reg MemRead,
    output reg MemWrite,
    output reg MemToReg,
    output reg Branch,

    output reg [2:0] ALUControl

);

    wire [6:0] opcode;
    wire [2:0] funct3;
    wire [6:0] funct7;

    assign opcode = instruction[6:0];
    assign funct3 = instruction[14:12];
    assign funct7 = instruction[31:25];

    always @(*) begin

        // Default control signals
        RegWrite = 0;
        ALUSrc = 0;
        MemRead = 0;
        MemWrite = 0;
        MemToReg = 0;
        Branch = 0;
        ALUControl = 3'b000;

        case (opcode)

            // R-type instructions
            7'b0110011: begin

                RegWrite = 1;

                case (funct3)

                    3'b000: begin
                        if (funct7 == 7'b0100000)
                            ALUControl = 3'b001; // SUB
                        else
                            ALUControl = 3'b000; // ADD
                    end

                    3'b111:
                        ALUControl = 3'b010; // AND

                    3'b110:
                        ALUControl = 3'b011; // OR

                    default:
                        RegWrite = 0;

                endcase

            end

            // ADDI
            7'b0010011: begin

                RegWrite = 1;
                ALUSrc = 1;
                ALUControl = 3'b000;

            end

            // LW
            7'b0000011: begin

                RegWrite = 1;
                ALUSrc = 1;
                MemRead = 1;
                MemToReg = 1;
                ALUControl = 3'b000;

            end

            // SW
            7'b0100011: begin

                ALUSrc = 1;
                MemWrite = 1;
                ALUControl = 3'b000;

            end

            // BEQ
            7'b1100011: begin

                Branch = 1;
                ALUControl = 3'b001;

            end

            default: begin
                // All signals remain at default values
            end

        endcase

    end

endmodule

module program_counter (
    input clk,
    input reset,
    input branch_taken,
    input [31:0] branch_target,
    output reg [31:0] PC
);

    always @(posedge clk) begin

        if (reset)
            PC <= 32'd0;

        else if (branch_taken)
            PC <= branch_target;

        else
            PC <= PC + 32'd4;

    end

endmodule

module instruction_memory (
    input [31:0] PC,
    output [31:0] instruction
);

    reg [31:0] memory [0:63];

    initial begin
        memory[0] = 32'h005201B3; // ADD
        memory[1] = 32'h405201B3; // SUB
        memory[2] = 32'h005271B3; // AND
        memory[3] = 32'h005261B3; // OR
        memory[4] = 32'h00A00113; // ADDI
        memory[5] = 32'h00402183; // LW
        memory[6] = 32'h00302023; // SW
        memory[7] = 32'h00310063; // BEQ
    end

    assign instruction = memory[PC[7:2]];

endmodule

module data_memory (
    input clk,
    input MemRead,
    input MemWrite,
    input [31:0] address,
    input [31:0] WriteData,
    output [31:0] ReadData
);

    reg [31:0] memory [0:63];

    // Initialize memory
    integer i;

    initial begin
        for (i = 0; i < 64; i = i + 1)
            memory[i] = 32'b0;
    end

    // Write operation (SW)
    always @(posedge clk) begin
        if (MemWrite)
            memory[address[7:2]] <= WriteData;
    end

    // Read operation (LW)
    assign ReadData = MemRead ?
                      memory[address[7:2]] : 32'b0;

endmodule

module riscv_processor (
    input clk,
    input reset,
    output [31:0] PC,
    output [31:0] instruction
);

    wire [31:0] next_PC;

    // Program Counter
    program_counter PC_UNIT (
        .clk(clk),
        .reset(reset),
        .branch_taken(1'b0),
        .branch_target(32'b0),
        .PC(PC)
    );

    // Instruction Memory
    instruction_memory IMEM (
        .PC(PC),
        .instruction(instruction)
    );

endmodule

module decode_stage (
    input clk,
    input [31:0] instruction,
    input RegWrite,
    input [31:0] WriteData,

    output [31:0] ReadData1,
    output [31:0] ReadData2,
    output RegWriteControl,
    output [2:0] ALUControl
);

    wire ALUSrc;
    wire MemRead;
    wire MemWrite;
    wire MemToReg;
    wire Branch;

    // Control Unit
    control_unit CU (
        .instruction(instruction),
        .RegWrite(RegWriteControl),
        .ALUSrc(ALUSrc),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .MemToReg(MemToReg),
        .Branch(Branch),
        .ALUControl(ALUControl)
    );

    // Register File
    register_file RF (
        .clk(clk),
        .RegWrite(RegWrite & RegWriteControl),
        .rs1(instruction[19:15]),
        .rs2(instruction[24:20]),
        .rd(instruction[11:7]),
        .WriteData(WriteData),
        .ReadData1(ReadData1),
        .ReadData2(ReadData2)
    );

endmodule

module execute_stage (
    input [31:0] instruction,
    input [31:0] ReadData1,
    input [31:0] ReadData2,

    output [31:0] ALUResult,
    output Zero,
    output [31:0] ImmExt
);

    wire [2:0] ALUControl;
    wire ALUSrc;
    wire MemRead;
    wire MemWrite;
    wire MemToReg;
    wire RegWrite;
    wire Branch;

    wire [31:0] ALUInputB;

    // Control Unit
    control_unit CU (
        .instruction(instruction),
        .RegWrite(RegWrite),
        .ALUSrc(ALUSrc),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .MemToReg(MemToReg),
        .Branch(Branch),
        .ALUControl(ALUControl)
    );

    // Immediate Generator
    immediate_generator IMM (
        .instruction(instruction),
        .ImmExt(ImmExt)
    );

    // MUX: Select ALU input B
    assign ALUInputB = ALUSrc ? ImmExt : ReadData2;

    // ALU
    alu ALU_UNIT (
        .A(ReadData1),
        .B(ALUInputB),
        .ALUControl(ALUControl),
        .Result(ALUResult),
        .Zero(Zero)
    );

endmodule

module memory_stage (
    input clk,
    input MemRead,
    input MemWrite,
    input MemToReg,

    input [31:0] ALUResult,
    input [31:0] WriteData,

    output [31:0] ReadData,
    output [31:0] WriteBackData
);

    // Data Memory
    data_memory DM (
        .clk(clk),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .address(ALUResult),
        .WriteData(WriteData),
        .ReadData(ReadData)
    );

    // Writeback MUX
    assign WriteBackData = MemToReg ?
                           ReadData : ALUResult;

endmodule

module riscv_single_cycle (
    input clk,
    input reset,

    output [31:0] PC,
    output [31:0] instruction,
    output [31:0] ALUResult,
    output [31:0] WriteBackData
);

    // Control signals
    wire RegWrite;
    wire ALUSrc;
    wire MemRead;
    wire MemWrite;
    wire MemToReg;
    wire Branch;
    wire [2:0] ALUControl;

    // Register File outputs
    wire [31:0] ReadData1;
    wire [31:0] ReadData2;

    // Immediate Generator output
    wire [31:0] ImmExt;

    // ALU signals
    wire [31:0] ALUInputB;
    wire Zero;

    // Memory output
    wire [31:0] MemoryReadData;

    // Branch signals
    wire branch_taken;
    wire [31:0] branch_target;

    // 1. Program Counter
    program_counter PC_UNIT (
        .clk(clk),
        .reset(reset),
        .branch_taken(branch_taken),
        .branch_target(branch_target),
        .PC(PC)
    );

    // 2. Instruction Memory
    instruction_memory IM (
        .PC(PC),
        .instruction(instruction)
    );

    // 3. Control Unit
    control_unit CU (
        .instruction(instruction),
        .RegWrite(RegWrite),
        .ALUSrc(ALUSrc),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .MemToReg(MemToReg),
        .Branch(Branch),
        .ALUControl(ALUControl)
    );

    // 4. Register File
    register_file RF (
        .clk(clk),
        .RegWrite(RegWrite),
        .rs1(instruction[19:15]),
        .rs2(instruction[24:20]),
        .rd(instruction[11:7]),
        .WriteData(WriteBackData),
        .ReadData1(ReadData1),
        .ReadData2(ReadData2)
    );

    // 5. Immediate Generator
    immediate_generator IMM (
        .instruction(instruction),
        .ImmExt(ImmExt)
    );

    // 6. ALU Input Selection
    assign ALUInputB = ALUSrc ? ImmExt : ReadData2;

    // 7. ALU
    alu ALU_UNIT (
        .A(ReadData1),
        .B(ALUInputB),
        .ALUControl(ALUControl),
        .Result(ALUResult),
        .Zero(Zero)
    );

    // 8. Data Memory
    data_memory DM (
        .clk(clk),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .address(ALUResult),
        .WriteData(ReadData2),
        .ReadData(MemoryReadData)
    );

    // 9. Writeback MUX
    assign WriteBackData = MemToReg ?
                           MemoryReadData : ALUResult;

    // 10. Branch Logic
    assign branch_taken = Branch & Zero;

    assign branch_target = PC + ImmExt;

endmodule

module if_stage (
    input clk,
    input reset,

    output [31:0] PC,
    output [31:0] instruction,
    output [31:0] PCPlus4
);

    // Program Counter
    program_counter PC_UNIT (
        .clk(clk),
        .reset(reset),
        .branch_taken(1'b0),
        .branch_target(32'b0),
        .PC(PC)
    );

    // Instruction Memory
    instruction_memory IM (
        .PC(PC),
        .instruction(instruction)
    );

    // Calculate next sequential address
    assign PCPlus4 = PC + 32'd4;

endmodule

module if_id_register (
    input clk,
    input reset,

    input [31:0] PC_in,
    input [31:0] PCPlus4_in,
    input [31:0] instruction_in,

    output reg [31:0] PC_out,
    output reg [31:0] PCPlus4_out,
    output reg [31:0] instruction_out
);

    always @(posedge clk) begin

        if (reset) begin
            PC_out <= 32'b0;
            PCPlus4_out <= 32'b0;
            instruction_out <= 32'b0;
        end

        else begin
            PC_out <= PC_in;
            PCPlus4_out <= PCPlus4_in;
            instruction_out <= instruction_in;
        end

    end

endmodule

module id_stage (
    input clk,
    input [31:0] PC,
    input [31:0] PCPlus4,
    input [31:0] instruction,

    input WB_RegWrite,
    input [4:0] WB_rd,
    input [31:0] WB_Data,

    output [31:0] ReadData1,
    output [31:0] ReadData2,

    output [31:0] ImmExt,

    output RegWrite,
    output ALUSrc,
    output MemRead,
    output MemWrite,
    output MemToReg,
    output Branch,
    output [2:0] ALUControl,

    output [4:0] rd,
    output [4:0] rs1,
    output [4:0] rs2,

    output [31:0] ID_PC,
    output [31:0] ID_PCPlus4
);

    wire [31:0] RF_ReadData1;
    wire [31:0] RF_ReadData2;

    assign rd = instruction[11:7];
    assign rs1 = instruction[19:15];
    assign rs2 = instruction[24:20];

    assign ID_PC = PC;
    assign ID_PCPlus4 = PCPlus4;

    control_unit CU (
        .instruction(instruction),
        .RegWrite(RegWrite),
        .ALUSrc(ALUSrc),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .MemToReg(MemToReg),
        .Branch(Branch),
        .ALUControl(ALUControl)
    );

    register_file RF (
        .clk(clk),
        .RegWrite(WB_RegWrite),
        .rs1(rs1),
        .rs2(rs2),
        .rd(WB_rd),
        .WriteData(WB_Data),
        .ReadData1(RF_ReadData1),
        .ReadData2(RF_ReadData2)
    );

    // WB-to-ID forwarding for first source
    assign ReadData1 =
        (WB_RegWrite && WB_rd != 0 && WB_rd == rs1)
        ? WB_Data : RF_ReadData1;

    // WB-to-ID forwarding for second source
    assign ReadData2 =
        (WB_RegWrite && WB_rd != 0 && WB_rd == rs2)
        ? WB_Data : RF_ReadData2;

    immediate_generator IMM (
        .instruction(instruction),
        .ImmExt(ImmExt)
    );

endmodule


module id_ex_register (
    input clk,
    input reset,

    input [31:0] PC_in,
    input [31:0] PCPlus4_in,
    input [31:0] ReadData1_in,
    input [31:0] ReadData2_in,
    input [31:0] ImmExt_in,

    input [4:0] rd_in,
    input [4:0] rs1_in,
    input [4:0] rs2_in,

    input RegWrite_in,
    input ALUSrc_in,
    input MemRead_in,
    input MemWrite_in,
    input MemToReg_in,
    input Branch_in,
    input [2:0] ALUControl_in,

    output reg [31:0] PC_out,
    output reg [31:0] PCPlus4_out,
    output reg [31:0] ReadData1_out,
    output reg [31:0] ReadData2_out,
    output reg [31:0] ImmExt_out,

    output reg [4:0] rd_out,
    output reg [4:0] rs1_out,
    output reg [4:0] rs2_out,

    output reg RegWrite_out,
    output reg ALUSrc_out,
    output reg MemRead_out,
    output reg MemWrite_out,
    output reg MemToReg_out,
    output reg Branch_out,
    output reg [2:0] ALUControl_out
);

    always @(posedge clk) begin

        if (reset) begin
            PC_out <= 0;
            PCPlus4_out <= 0;
            ReadData1_out <= 0;
            ReadData2_out <= 0;
            ImmExt_out <= 0;

            rd_out <= 0;
            rs1_out <= 0;
            rs2_out <= 0;

            RegWrite_out <= 0;
            ALUSrc_out <= 0;
            MemRead_out <= 0;
            MemWrite_out <= 0;
            MemToReg_out <= 0;
            Branch_out <= 0;
            ALUControl_out <= 0;
        end

        else begin
            PC_out <= PC_in;
            PCPlus4_out <= PCPlus4_in;
            ReadData1_out <= ReadData1_in;
            ReadData2_out <= ReadData2_in;
            ImmExt_out <= ImmExt_in;

            rd_out <= rd_in;
            rs1_out <= rs1_in;
            rs2_out <= rs2_in;

            RegWrite_out <= RegWrite_in;
            ALUSrc_out <= ALUSrc_in;
            MemRead_out <= MemRead_in;
            MemWrite_out <= MemWrite_in;
            MemToReg_out <= MemToReg_in;
            Branch_out <= Branch_in;
            ALUControl_out <= ALUControl_in;
        end

    end

endmodule

module ex_stage_pipe (
    input [31:0] PC,
    input [31:0] ReadData1,
    input [31:0] ReadData2,
    input [31:0] ImmExt,

    input ALUSrc,
    input Branch,
    input [2:0] ALUControl,

    output [31:0] ALUResult,
    output Zero,
    output BranchTaken,
    output [31:0] BranchTarget
);

    wire [31:0] ALUInputB;

    // Select second ALU operand
    assign ALUInputB = ALUSrc ? ImmExt : ReadData2;

    // ALU
    alu ALU_UNIT (
        .A(ReadData1),
        .B(ALUInputB),
        .ALUControl(ALUControl),
        .Result(ALUResult),
        .Zero(Zero)
    );

    // Branch decision
    assign BranchTaken = Branch & Zero;

    // Branch target calculation
    assign BranchTarget = PC + ImmExt;

endmodule

module ex_mem_register (
    input clk,
    input reset,

    input [31:0] ALUResult_in,
    input [31:0] StoreData_in,
    input [31:0] BranchTarget_in,

    input [4:0] rd_in,

    input RegWrite_in,
    input MemRead_in,
    input MemWrite_in,
    input MemToReg_in,
    input BranchTaken_in,

    output reg [31:0] ALUResult_out,
    output reg [31:0] StoreData_out,
    output reg [31:0] BranchTarget_out,

    output reg [4:0] rd_out,

    output reg RegWrite_out,
    output reg MemRead_out,
    output reg MemWrite_out,
    output reg MemToReg_out,
    output reg BranchTaken_out
);

    always @(posedge clk) begin

        if (reset) begin
            ALUResult_out <= 0;
            StoreData_out <= 0;
            BranchTarget_out <= 0;

            rd_out <= 0;

            RegWrite_out <= 0;
            MemRead_out <= 0;
            MemWrite_out <= 0;
            MemToReg_out <= 0;
            BranchTaken_out <= 0;
        end

        else begin
            ALUResult_out <= ALUResult_in;
            StoreData_out <= StoreData_in;
            BranchTarget_out <= BranchTarget_in;

            rd_out <= rd_in;

            RegWrite_out <= RegWrite_in;
            MemRead_out <= MemRead_in;
            MemWrite_out <= MemWrite_in;
            MemToReg_out <= MemToReg_in;
            BranchTaken_out <= BranchTaken_in;
        end

    end

endmodule

module mem_stage (
    input clk,
    input MemRead,
    input MemWrite,
    input [31:0] ALUResult,
    input [31:0] WriteData,
    output [31:0] MemoryReadData
);

    data_memory DM (
        .clk(clk),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .address(ALUResult),
        .WriteData(WriteData),
        .ReadData(MemoryReadData)
    );

endmodule


module mem_wb_register (
    input clk,
    input reset,

    input [31:0] ALUResult_in,
    input [31:0] MemoryReadData_in,
    input [4:0] rd_in,
    input RegWrite_in,
    input MemToReg_in,

    output reg [31:0] ALUResult_out,
    output reg [31:0] MemoryReadData_out,
    output reg [4:0] rd_out,
    output reg RegWrite_out,
    output reg MemToReg_out,

    output [31:0] WriteBackData
);

    always @(posedge clk) begin
        if (reset) begin
            ALUResult_out <= 0;
            MemoryReadData_out <= 0;
            rd_out <= 0;
            RegWrite_out <= 0;
            MemToReg_out <= 0;
        end
        else begin
            ALUResult_out <= ALUResult_in;
            MemoryReadData_out <= MemoryReadData_in;
            rd_out <= rd_in;
            RegWrite_out <= RegWrite_in;
            MemToReg_out <= MemToReg_in;
        end
    end

    // Select memory data for LW,
    // or ALU result for arithmetic instructions.
    assign WriteBackData =
        MemToReg_out ? MemoryReadData_out : ALUResult_out;

endmodule

module wb_stage (
    input clk,
    input RegWrite,
    input [4:0] rd,
    input [31:0] WriteBackData,
    input [4:0] rs1,
    input [4:0] rs2,
    output [31:0] ReadData1,
    output [31:0] ReadData2
);

    register_file RF (
        .clk(clk),
        .RegWrite(RegWrite),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .WriteData(WriteBackData),
        .ReadData1(ReadData1),
        .ReadData2(ReadData2)
    );

endmodule


module riscv_pipelined (
    input clk,
    input reset,

    output [31:0] PC_out,
    output [31:0] WB_Data_out,
    output WB_RegWrite_out,
    output [4:0] WB_rd_out,
    output BranchTaken_out
);

    // ==================================
    // ALL PIPELINE SIGNALS
    // ==================================

    // IF signals
    wire [31:0] PC;
    wire [31:0] Instruction;
    wire [31:0] PCPlus4;

    wire [31:0] IFID_PC;
    wire [31:0] IFID_PCPlus4;
    wire [31:0] IFID_Instruction;

    // ID signals
    wire [31:0] ID_ReadData1;
    wire [31:0] ID_ReadData2;
    wire [31:0] ID_ImmExt;

    wire ID_RegWrite;
    wire ID_ALUSrc;
    wire ID_MemRead;
    wire ID_MemWrite;
    wire ID_MemToReg;
    wire ID_Branch;
    wire [2:0] ID_ALUControl;

    wire [4:0] ID_rd;
    wire [4:0] ID_rs1;
    wire [4:0] ID_rs2;

    wire [31:0] ID_PC;
    wire [31:0] ID_PCPlus4;

    // ID/EX signals
    wire [31:0] EX_PC;
    wire [31:0] EX_PCPlus4;
    wire [31:0] EX_ReadData1;
    wire [31:0] EX_ReadData2;
    wire [31:0] EX_ImmExt;

    wire [4:0] EX_rd;
    wire [4:0] EX_rs1;
    wire [4:0] EX_rs2;

    wire EX_RegWrite;
    wire EX_ALUSrc;
    wire EX_MemRead;
    wire EX_MemWrite;
    wire EX_MemToReg;
    wire EX_Branch;
    wire [2:0] EX_ALUControl;

    // EX signals
    wire [31:0] EX_ALUResult;
  wire [1:0] ForwardA;
wire [1:0] ForwardB;

wire [31:0] EX_ForwardedA;
wire [31:0] EX_ForwardedB;
    wire EX_Zero;
    wire EX_BranchTaken;
    wire [31:0] EX_BranchTarget;

    // MEM signals
    wire [31:0] MEM_ALUResult;
    wire [31:0] MEM_StoreData;
    wire [31:0] MEM_BranchTarget;
    wire [31:0] MEM_ReadData;

    wire [4:0] MEM_rd;

    wire MEM_RegWrite;
    wire MEM_MemRead;
    wire MEM_MemWrite;
    wire MEM_MemToReg;
    wire MEM_BranchTaken;

    // WB signals
    wire [31:0] WB_ALUResult;
    wire [31:0] WB_MemoryReadData;
    wire [4:0] WB_rd;

    wire WB_RegWrite;
    wire WB_MemToReg;
    wire [31:0] WB_Data;

    // Hazard signal
    wire LoadUseStall;


    // ==================================
    // HAZARD DETECTION UNIT
    // ==================================
hazard_detection_unit HAZARD_UNIT (
    .ID_EX_MemRead(EX_MemRead),
    .ID_EX_rd(EX_rd),
    .IF_ID_instruction(IFID_Instruction),
    .Stall(LoadUseStall)
);

    // ==================================
    // IF STAGE
    // ==================================

    program_counter_pipe PC_UNIT (
        .clk(clk),
        .reset(reset),
        .stall(LoadUseStall),
        .branch_taken(EX_BranchTaken),
        .branch_target(EX_BranchTarget),
        .PC(PC)
    );

    instruction_memory IM (
        .PC(PC),
        .instruction(Instruction)
    );

    assign PCPlus4 = PC + 32'd4;
    assign PC_out = PC;


    // ==================================
    // IF/ID PIPELINE REGISTER
    // ==================================

    if_id_register_pipe IF_ID (
        .clk(clk),
        .reset(reset),
        .stall(LoadUseStall),
        .flush(EX_BranchTaken),

        .PC_in(PC),
        .PCPlus4_in(PCPlus4),
        .instruction_in(Instruction),

        .PC_out(IFID_PC),
        .PCPlus4_out(IFID_PCPlus4),
        .instruction_out(IFID_Instruction)
    );


    // ==================================
    // ID STAGE
    // ==================================

    id_stage ID (
        .clk(clk),
        .PC(IFID_PC),
        .PCPlus4(IFID_PCPlus4),
        .instruction(IFID_Instruction),

        .WB_RegWrite(WB_RegWrite),
        .WB_rd(WB_rd),
        .WB_Data(WB_Data),

        .ReadData1(ID_ReadData1),
        .ReadData2(ID_ReadData2),
        .ImmExt(ID_ImmExt),

        .RegWrite(ID_RegWrite),
        .ALUSrc(ID_ALUSrc),
        .MemRead(ID_MemRead),
        .MemWrite(ID_MemWrite),
        .MemToReg(ID_MemToReg),
        .Branch(ID_Branch),
        .ALUControl(ID_ALUControl),

        .rd(ID_rd),
        .rs1(ID_rs1),
        .rs2(ID_rs2),

        .ID_PC(ID_PC),
        .ID_PCPlus4(ID_PCPlus4)
    );


    // ==================================
    // ID/EX PIPELINE REGISTER
    // ==================================

    id_ex_register ID_EX (
        .clk(clk),
        .reset(reset | LoadUseStall | EX_BranchTaken),

        .PC_in(ID_PC),
        .PCPlus4_in(ID_PCPlus4),
        .ReadData1_in(ID_ReadData1),
        .ReadData2_in(ID_ReadData2),
        .ImmExt_in(ID_ImmExt),

        .rd_in(ID_rd),
        .rs1_in(ID_rs1),
        .rs2_in(ID_rs2),

        .RegWrite_in(ID_RegWrite),
        .ALUSrc_in(ID_ALUSrc),
        .MemRead_in(ID_MemRead),
        .MemWrite_in(ID_MemWrite),
        .MemToReg_in(ID_MemToReg),
        .Branch_in(ID_Branch),
        .ALUControl_in(ID_ALUControl),

        .PC_out(EX_PC),
        .PCPlus4_out(EX_PCPlus4),
        .ReadData1_out(EX_ReadData1),
        .ReadData2_out(EX_ReadData2),
        .ImmExt_out(EX_ImmExt),

        .rd_out(EX_rd),
        .rs1_out(EX_rs1),
        .rs2_out(EX_rs2),

        .RegWrite_out(EX_RegWrite),
        .ALUSrc_out(EX_ALUSrc),
        .MemRead_out(EX_MemRead),
        .MemWrite_out(EX_MemWrite),
        .MemToReg_out(EX_MemToReg),
        .Branch_out(EX_Branch),
        .ALUControl_out(EX_ALUControl)
    );


    // ==================================
    // FORWARDING UNIT
    // ==================================

    forwarding_unit FORWARD_UNIT (
        .EX_rs1(EX_rs1),
        .EX_rs2(EX_rs2),

        .MEM_RegWrite(MEM_RegWrite),
        .MEM_rd(MEM_rd),
        .MEM_MemToReg(MEM_MemToReg),

        .WB_RegWrite(WB_RegWrite),
        .WB_rd(WB_rd),

        .ForwardA(ForwardA),
        .ForwardB(ForwardB)
    );

    // ==================================
    // FORWARDING MULTIPLEXERS
    // ==================================

    assign EX_ForwardedA =
        (ForwardA == 2'b10) ? MEM_ALUResult :
        (ForwardA == 2'b01) ? WB_Data :
                              EX_ReadData1;

    assign EX_ForwardedB =
        (ForwardB == 2'b10) ? MEM_ALUResult :
        (ForwardB == 2'b01) ? WB_Data :
                              EX_ReadData2;


    // ==================================
    // EX STAGE
    // ==================================

    ex_stage_pipe EX (
        .PC(EX_PC),
        .ReadData1(EX_ForwardedA),
        .ReadData2(EX_ForwardedB),
        .ImmExt(EX_ImmExt),

        .ALUSrc(EX_ALUSrc),
        .Branch(EX_Branch),
        .ALUControl(EX_ALUControl),

        .ALUResult(EX_ALUResult),
        .Zero(EX_Zero),
        .BranchTaken(EX_BranchTaken),
        .BranchTarget(EX_BranchTarget)
    );

    // ==================================
    // EX/MEM PIPELINE REGISTER
    // ==================================

    ex_mem_register EX_MEM (
        .clk(clk),
        .reset(reset),

        .ALUResult_in(EX_ALUResult),
.StoreData_in(EX_ForwardedB),
      .BranchTarget_in(EX_BranchTarget),

        .rd_in(EX_rd),

        .RegWrite_in(EX_RegWrite),
        .MemRead_in(EX_MemRead),
        .MemWrite_in(EX_MemWrite),
        .MemToReg_in(EX_MemToReg),
        .BranchTaken_in(EX_BranchTaken),

        .ALUResult_out(MEM_ALUResult),
        .StoreData_out(MEM_StoreData),
        .BranchTarget_out(MEM_BranchTarget),

        .rd_out(MEM_rd),

        .RegWrite_out(MEM_RegWrite),
        .MemRead_out(MEM_MemRead),
        .MemWrite_out(MEM_MemWrite),
        .MemToReg_out(MEM_MemToReg),
        .BranchTaken_out(MEM_BranchTaken)
    );


    // ==================================
    // MEM STAGE
    // ==================================

    mem_stage MEM (
        .clk(clk),
        .MemRead(MEM_MemRead),
        .MemWrite(MEM_MemWrite),
        .ALUResult(MEM_ALUResult),
        .WriteData(MEM_StoreData),
        .MemoryReadData(MEM_ReadData)
    );


    // ==================================
    // MEM/WB PIPELINE REGISTER
    // ==================================

    mem_wb_register MEM_WB (
        .clk(clk),
        .reset(reset),

        .ALUResult_in(MEM_ALUResult),
        .MemoryReadData_in(MEM_ReadData),
        .rd_in(MEM_rd),
        .RegWrite_in(MEM_RegWrite),
        .MemToReg_in(MEM_MemToReg),

        .ALUResult_out(WB_ALUResult),
        .MemoryReadData_out(WB_MemoryReadData),
        .rd_out(WB_rd),
        .RegWrite_out(WB_RegWrite),
        .MemToReg_out(WB_MemToReg),

        .WriteBackData(WB_Data)
    );


    // ==================================
    // WB STAGE OUTPUTS
    // ==================================

    assign WB_Data_out = WB_Data;
    assign WB_RegWrite_out = WB_RegWrite;
    assign WB_rd_out = WB_rd;
assign BranchTaken_out = EX_BranchTaken;
endmodule


module hazard_detection_unit (
    input ID_EX_MemRead,
    input [4:0] ID_EX_rd,
    input [31:0] IF_ID_instruction,

    output Stall,
    output PCWrite,
    output IFIDWrite,
    output ControlFlush
);

    wire [4:0] IF_ID_rs1;
    wire [4:0] IF_ID_rs2;

    wire Uses_rs2;

    assign IF_ID_rs1 = IF_ID_instruction[19:15];
    assign IF_ID_rs2 = IF_ID_instruction[24:20];

    // R-type, SW and BEQ instructions use rs2.
    assign Uses_rs2 =
        (IF_ID_instruction[6:0] == 7'b0110011) ||
        (IF_ID_instruction[6:0] == 7'b0100011) ||
        (IF_ID_instruction[6:0] == 7'b1100011);

    // Detect load-use data hazard.
    assign Stall =
        ID_EX_MemRead &&
        (ID_EX_rd != 5'b00000) &&
        (
            (ID_EX_rd == IF_ID_rs1) ||
            (Uses_rs2 && (ID_EX_rd == IF_ID_rs2))
        );

    // Stall control signals.
    assign PCWrite = ~Stall;
    assign IFIDWrite = ~Stall;
    assign ControlFlush = Stall;

endmodule

module program_counter_pipe(
    input clk,
    input reset,
    input stall,
    input branch_taken,
    input [31:0] branch_target,
    output reg [31:0] PC
);

always @(posedge clk) begin
    if (reset)
        PC <= 0;
    else if (branch_taken)
        PC <= branch_target;
    else if (!stall)
        PC <= PC + 4;
end

endmodule

module if_id_register_pipe(
    input clk,
    input reset,
    input stall,
    input flush,

    input [31:0] PC_in,
    input [31:0] PCPlus4_in,
    input [31:0] instruction_in,

    output reg [31:0] PC_out,
    output reg [31:0] PCPlus4_out,
    output reg [31:0] instruction_out
);

always @(posedge clk) begin
    if (reset || flush) begin
        PC_out <= 0;
        PCPlus4_out <= 0;
        instruction_out <= 0;
    end
    else if (!stall) begin
        PC_out <= PC_in;
        PCPlus4_out <= PCPlus4_in;
        instruction_out <= instruction_in;
    end
end

endmodule

module forwarding_unit(
    input [4:0] EX_rs1,
    input [4:0] EX_rs2,

    input MEM_RegWrite,
    input [4:0] MEM_rd,
    input MEM_MemToReg,

    input WB_RegWrite,
    input [4:0] WB_rd,

    output reg [1:0] ForwardA,
    output reg [1:0] ForwardB
);

always @(*) begin

    ForwardA = 2'b00;
    ForwardB = 2'b00;

    // Forwarding for first ALU operand
    if (MEM_RegWrite && MEM_rd != 0 &&
        MEM_rd == EX_rs1 && !MEM_MemToReg)
        ForwardA = 2'b10;

    else if (WB_RegWrite && WB_rd != 0 &&
             WB_rd == EX_rs1)
        ForwardA = 2'b01;


    // Forwarding for second ALU operand / store data
    if (MEM_RegWrite && MEM_rd != 0 &&
        MEM_rd == EX_rs2 && !MEM_MemToReg)
        ForwardB = 2'b10;

    else if (WB_RegWrite && WB_rd != 0 &&
             WB_rd == EX_rs2)
        ForwardB = 2'b01;

end

endmodule

