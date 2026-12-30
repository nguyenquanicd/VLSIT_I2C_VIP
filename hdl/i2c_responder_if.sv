// SPDX-License-Identifier: Apache-2.0
package i2c_responder_pkg;
  timeunit 1ns; timeprecision 1ps;
  class packet;
    bit [63:0] address;
    bit [31:0] id,meta,code;
    bit write;
    int unsigned delay_cycles,count;
    logic [31:0] data[$],mask[$],side[$];
    function logic [31:0] word(int unsigned i);
      return i<data.size()?data[i]:0;
    endfunction
    function logic [31:0] strobe(int unsigned i);
      return i<mask.size()?mask[i]:'1;
    endfunction
    function logic [31:0] aux(int unsigned i);
      return i<side.size()?side[i]:0;
    endfunction
  endclass
endpackage

interface i2c_responder_if  (
  input logic clk,rst_n,
  input logic scl,sda,output logic scl_low,sda_low
);
  timeunit 1ns; timeprecision 1ps;
  import i2c_responder_pkg::*;
  mailbox #(packet) requests=new();
  mailbox #(packet) replies=new();
  bit blocking_reply=0;
  bit running=0;
  int unsigned reset_epoch=0;
  task automatic next_reply(output packet p);
    if(blocking_reply) replies.get(p);
    else if(!replies.try_get(p)) p=new();
  endtask

  bit [9:0] address=10'h20;
  bit ten_bit,selected10;
  task automatic read_octet(output logic [7:0] v);
    for(int i=7;i>=0;i--) begin @(posedge scl); v[i]=sda; end
  endtask
  task automatic acknowledge(input bit yes);
    @(negedge scl); sda_low=yes; @(posedge scl); @(negedge scl); sda_low=0;
  endtask
  function automatic byte unsigned pec(input byte unsigned bytes[$]);
    byte unsigned c;
    c=0;
    foreach(bytes[i]) begin
      c^=bytes[i];
      repeat(8) c=c[7]?(c<<1)^8'h07:c<<1;
    end
    return c;
  endfunction
  task automatic recover_bus();
    sda_low=0; scl_low=0;
    repeat(9) begin
      if(sda===1) break;
      scl_low=1; @(posedge clk); scl_low=0; wait(scl===1); @(posedge clk);
    end
    scl_low=1; sda_low=1; @(posedge clk); scl_low=0;
    wait(scl===1); @(posedge clk); sda_low=0;
  endtask

  task automatic idle();
    scl_low=0; sda_low=0; selected10=0;
  endtask

  task automatic respond();
    packet q,r;
    wait(sda===0 && scl===1);
    forever begin
      logic [7:0] address_byte,v;
      bit matched,rd,again;
      q=new(); again=0;
      read_octet(address_byte);
      rd=address_byte[0];
      if(address_byte[7:3]==5'b00001) begin
        q.meta=address_byte; requests.put(q);
        wait(scl===0); @(posedge scl); @(negedge scl);
        wait(scl===1 && sda===0); continue;
      end
      matched=ten_bit?(address_byte[7:1]=={5'b11110,address[9:8]} && (!rd || selected10)):address_byte[7:1]==address[6:0];
      if(!matched) begin @(negedge scl); return; end
      if(ten_bit && !rd) begin
        acknowledge(1); read_octet(v); selected10=(v==address[7:0]);
        if(!selected10) begin @(negedge scl); return; end
      end
      q.address=address; q.write=!rd; next_reply(r);
      @(negedge scl); scl_low=1; sda_low=!r.code[0];
      repeat(r.delay_cycles+1) @(posedge clk); scl_low=0;
      @(posedge scl); @(negedge scl); sda_low=0;
      if(r.code[0]) return;
      fork
        begin
          if(rd) begin
            foreach(r.data[i]) begin
              for(int j=7;j>=0;j--) begin
                sda_low=!r.data[i][j]; @(posedge scl); @(negedge scl);
              end
              sda_low=0; @(posedge scl);
              if(sda!==0) break;
              @(negedge scl);
            end
          end else forever begin
            read_octet(v); q.data.push_back(v);
            acknowledge(!r.count || q.data.size()<=r.count);
          end
          wait(1'b0);
        end
        begin
          forever begin
            @(sda);
            if(scl===1) begin again=!sda; break; end
          end
        end
      join_any
      disable fork;
      sda_low=0; requests.put(q);
      if(!again) begin selected10=0; return; end
    end
  endtask

  task automatic serve();
    if(running) $fatal(1,"Responder already active");
    running=1;
    idle();
    forever begin
      wait(rst_n===1);
      fork
        begin forever respond(); end
        wait(rst_n!==1);
      join_any
      disable fork;
      idle();
      reset_epoch++;
    end
  endtask
endinterface
