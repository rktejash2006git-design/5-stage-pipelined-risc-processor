// Educational RV32I subset, five-stage pipeline. Verilog-2001.
module risc_core(input clk, input reset, output [31:0] debug_pc);
  reg [31:0] pc;
  reg [31:0] imem [0:255], dmem [0:255], regs [0:31];
  assign debug_pc = pc;
  reg [31:0] ifid_pc, ifid_insn;
  reg ifid_valid;
  reg idex_valid;
  reg [31:0] idex_pc, idex_a, idex_b, idex_imm;
  reg [4:0] idex_rs1, idex_rs2, idex_rd;
  reg [6:0] idex_op, idex_f7;
  reg [2:0] idex_f3;
  reg idex_we, idex_load, idex_store;
  reg exmem_valid, exmem_we, exmem_load, exmem_store;
  reg [4:0] exmem_rd;
  reg [31:0] exmem_result, exmem_b;
  reg memwb_valid, memwb_we;
  reg [4:0] memwb_rd;
  reg [31:0] memwb_data;
  localparam R=7'b0110011, I=7'b0010011, L=7'b0000011,
             S=7'b0100011, B=7'b1100011, U=7'b0110111,
             J=7'b1101111, A=7'b0010111, JR=7'b1100111;
  wire [6:0] op=ifid_insn[6:0];
  wire [2:0] f3=ifid_insn[14:12];
  wire [6:0] f7=ifid_insn[31:25];
  wire [4:0] rs1=ifid_insn[19:15], rs2=ifid_insn[24:20], rd=ifid_insn[11:7];
  wire uses1=(op==R || op==I || op==L || op==S || op==B || op==JR);
  wire uses2=(op==R || op==S || op==B);
  wire valid_r=op==R && (f7==0 || (f7==7'b0100000 && (f3==0 || f3==5)));
  wire valid_i=op==I && ((f3!=1 && f3!=5) || (f3==1 && f7==0) || (f3==5 && (f7==0 || f7==7'b0100000)));
  wire load=op==L && f3==2, store=op==S && f3==2;
  wire we=valid_r || valid_i || load || op==U || op==A || op==J || (op==JR && f3==0);
  reg [31:0] imm;
  always @* begin
    case(op)
      S: imm={{20{ifid_insn[31]}},ifid_insn[31:25],ifid_insn[11:7]};
      B: imm={{19{ifid_insn[31]}},ifid_insn[31],ifid_insn[7],ifid_insn[30:25],ifid_insn[11:8],1'b0};
      U,A: imm={ifid_insn[31:12],12'b0};
      J: imm={{11{ifid_insn[31]}},ifid_insn[31],ifid_insn[19:12],ifid_insn[20],ifid_insn[30:21],1'b0};
      default: imm={{20{ifid_insn[31]}},ifid_insn[31:20]};
    endcase
  end
  wire wb=memwb_valid && memwb_we && memwb_rd!=0;
  wire [31:0] read_a=rs1==0 ? 0 : (wb && memwb_rd==rs1 ? memwb_data : regs[rs1]);
  wire [31:0] read_b=rs2==0 ? 0 : (wb && memwb_rd==rs2 ? memwb_data : regs[rs2]);
  wire stall=ifid_valid && idex_valid && idex_load && idex_rd!=0 && ((uses1 && rs1==idex_rd)||(uses2 && rs2==idex_rd));
  reg [31:0] fa,fb, rhs, result, target;
  reg redirect;
  always @* begin
    fa=idex_a; fb=idex_b;
    if (wb && memwb_rd==idex_rs1) fa=memwb_data;
    if (wb && memwb_rd==idex_rs2) fb=memwb_data;
    if (exmem_valid && exmem_we && !exmem_load && exmem_rd!=0) begin
      if (exmem_rd==idex_rs1) fa=exmem_result;
      if (exmem_rd==idex_rs2) fb=exmem_result;
    end
    rhs=idex_op==R ? fb : idex_imm;
    result=0; target=idex_pc+idex_imm; redirect=0;
    case(idex_op)
      R,I: case(idex_f3)
        0: result=(idex_op==R && idex_f7[5]) ? fa-rhs : fa+rhs;
        1: result=fa << rhs[4:0];
        2: result=($signed(fa)<$signed(rhs)) ? 1 : 0;
        3: result=(fa<rhs) ? 1 : 0;
        4: result=fa^rhs;
        5: if(idex_f7[5]) result=$signed(fa) >>> rhs[4:0]; else result=fa >> rhs[4:0];
        6: result=fa|rhs;
        7: result=fa&rhs;
      endcase
      L,S: result=fa+idex_imm;
      U: result=idex_imm;
      A: result=idex_pc+idex_imm;
      J: begin result=idex_pc+4; redirect=1; end
      JR: if(idex_f3==0) begin result=idex_pc+4; target=(fa+idex_imm)&32'hfffffffe; redirect=1; end
      B: case(idex_f3)
        0: redirect=fa==fb;
        1: redirect=fa!=fb;
        4: redirect=$signed(fa)<$signed(fb);
        5: redirect=$signed(fa)>=$signed(fb);
        6: redirect=fa<fb;
        7: redirect=fa>=fb;
        default: redirect=0;
      endcase
      default: result=0;
    endcase
  end
  integer k;
  always @(posedge clk) begin
    if(reset) begin
      pc<=0; ifid_valid<=0; idex_valid<=0; exmem_valid<=0; memwb_valid<=0;
      for(k=0;k<32;k=k+1) regs[k]<=0;
    end else begin
      // WB
      if(wb) regs[memwb_rd]<=memwb_data;
      regs[0]<=0;
      // MEM: aligned, in-range word accesses only
      memwb_valid<=exmem_valid; memwb_we<=exmem_we; memwb_rd<=exmem_rd;
      if(exmem_load) begin
        if(exmem_result[1:0]==0 && exmem_result<1024) memwb_data<=dmem[exmem_result[9:2]];
        else memwb_data<=0;
      end else memwb_data<=exmem_result;
      if(exmem_valid && exmem_store && exmem_result[1:0]==0 && exmem_result<1024)
        dmem[exmem_result[9:2]]<=exmem_b;
      // EX
      exmem_valid<=idex_valid; exmem_we<=idex_we; exmem_load<=idex_load;
      exmem_store<=idex_store; exmem_rd<=idex_rd; exmem_result<=result; exmem_b<=fb;
      // IF and ID: redirect takes priority over stall
      if(idex_valid && redirect) begin
        pc<=target; ifid_valid<=0; idex_valid<=0;
      end else if(stall) begin
        idex_valid<=0;
      end else begin
        ifid_pc<=pc;
        if(pc<1024 && pc[1:0]==0) ifid_insn<=imem[pc[9:2]]; else ifid_insn<=32'h00000013;
        ifid_valid<=1; pc<=pc+4;
        idex_valid<=ifid_valid; idex_pc<=ifid_pc;
        idex_a<=read_a; idex_b<=read_b; idex_imm<=imm;
        idex_rs1<=rs1; idex_rs2<=rs2; idex_rd<=rd;
        idex_op<=op; idex_f3<=f3; idex_f7<=f7;
        idex_we<=we; idex_load<=load; idex_store<=store;
      end
    end
  end
endmodule
