`timescale 1ns/1ps
module tb_risc_core;
  reg clk=0, reset=1;
  wire [31:0] pc;
  risc_core dut(clk, reset, pc);
  always #5 clk=~clk;
  function [31:0] enc_i;
    input integer imm; input [4:0] rs; input [2:0] f; input [4:0] rd; input [6:0] op;
    begin enc_i={imm[11:0],rs,f,rd,op}; end
  endfunction
  function [31:0] enc_r;
    input [6:0] f7; input [4:0] rs2,rs1; input [2:0] f; input [4:0] rd;
    begin enc_r={f7,rs2,rs1,f,rd,7'h33}; end
  endfunction
  function [31:0] enc_s;
    input integer imm; input [4:0] rs2,rs1;
    begin enc_s={imm[11:5],rs2,rs1,3'b010,imm[4:0],7'h23}; end
  endfunction
  function [31:0] enc_b;
    input integer imm; input [4:0] rs2,rs1; input [2:0] f;
    begin enc_b={imm[12],imm[10:5],rs2,rs1,f,imm[4:1],imm[11],7'h63}; end
  endfunction
  function [31:0] enc_j;
    input integer imm; input [4:0] rd;
    begin enc_j={imm[20],imm[10:1],imm[11],imm[19:12],rd,7'h6f}; end
  endfunction
  integer i, errors=0, stalls=0;
  always @(posedge clk) if(!reset && dut.stall) stalls=stalls+1;
  task check;
    input [31:0] actual, expected; input [255:0] label;
    begin if(actual !== expected) begin $display("FAIL %0s got %h expected %h", label,actual,expected); errors=errors+1; end end
  endtask
  initial begin
    $dumpfile("pipeline.vcd"); $dumpvars(0,tb_risc_core);
    for(i=0;i<256;i=i+1) begin dut.imem[i]=32'h13; dut.dmem[i]=0; end
    dut.imem[0]=enc_i(5,0,0,1,7'h13); // addi x1,x0,5
    dut.imem[1]=enc_i(7,1,0,2,7'h13); // x2=12 forwarding
    dut.imem[2]=enc_r(0,1,2,0,3); // x3=17
    dut.imem[3]=enc_s(0,3,0); // mem[0]=17 store forwarding
    dut.imem[4]=enc_i(0,0,2,4,7'h03); // lw x4,0(x0)
    dut.imem[5]=enc_r(0,1,4,0,5); // x5=22 load-use stall
    dut.imem[6]=enc_b(8,5,5,0); // taken branch skips next
    dut.imem[7]=enc_i(99,0,0,6,7'h13);
    dut.imem[8]=enc_i(-1,5,0,7,7'h13); // x7=21
    dut.imem[9]=enc_b(8,1,2,0); // not taken
    dut.imem[10]=enc_i(3,0,0,8,7'h13);
    dut.imem[11]=enc_j(8,9); // x9=48; skip next
    dut.imem[12]=enc_s(4,1,0); // wrong-path store
    dut.imem[13]=enc_i(9,0,0,0,7'h13); // x0 stays zero
    dut.imem[14]=enc_r(7'h20,1,7,0,10); // x10=16
    dut.imem[15]=enc_i(-8,0,0,11,7'h13);
    dut.imem[16]=enc_i(1026,11,5,12,7'h13); // srai x12,x11,2 = -2
    repeat(2) @(negedge clk); reset=0;
    repeat(45) @(negedge clk);
    check(dut.regs[0],0,"x0"); check(dut.regs[1],5,"x1");
    check(dut.regs[2],12,"EX forwarding"); check(dut.regs[3],17,"ALU add");
    check(dut.dmem[0],17,"store"); check(dut.regs[4],17,"load");
    check(dut.regs[5],22,"load-use"); check(dut.regs[6],0,"branch flush");
    check(dut.regs[7],21,"negative immediate"); check(dut.regs[8],3,"not-taken branch");
    check(dut.regs[9],48,"JAL link"); check(dut.dmem[1],0,"wrong-path store");
    check(dut.regs[10],16,"SUB"); check(dut.regs[12],32'hfffffffe,"SRAI");
    check(stalls,1,"stall count");
    if(errors==0) $display("PASS: all directed checks"); else $fatal(1,"%0d checks failed",errors);
    $finish;
  end
endmodule
