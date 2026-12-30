// SPDX-License-Identifier: Apache-2.0
package i2c_responder_pkg;
  timeunit 1ns; timeprecision 1ps;
  class packet;
    longint unsigned ticket;
    int unsigned epoch;
    bit needs_reply;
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
  bit flush_on_reset=0;
  int unsigned reset_epoch=0;
  bit ticket_mode=0;
  event answer_available;
  packet issued[longint unsigned],answers[longint unsigned];
  task automatic next_reply(output packet p);
    if(blocking_reply) replies.get(p);
    else if(!replies.try_get(p)) p=new();
  endtask

  bit [9:0] address=10'h20;
  bit ten_bit,selected10;
  // Optional per-byte response timing. side[i][30:0] is the stretch
  // interval, bit 31 requests a NACK on a received write byte.
  bit byte_policy;
  task automatic hold_byte(input packet r,input int unsigned index);
    logic [31:0] policy;
    if(!byte_policy) return;
    policy=r.aux(index);
    if(policy[30:0]) begin
      scl_low=1;
      repeat(policy[30:0]) @(posedge clk);
      scl_low=0;
    end
  endtask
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


  bit arp_enabled,arp_resolved,arp_valid,arp_query;
  bit [127:0] udid;
  bit [7:0] arp_command;
  bit arp_persistent,arp_has_default,arp_random_id;
  bit [6:0] arp_default_addr;
  function automatic void reset_arp_state();
    arp_resolved=0; arp_query=0;
    if(arp_has_default) begin
      address=arp_default_addr; arp_valid=1;
    end else if(!arp_persistent) arp_valid=0;
    if(arp_random_id) udid[31:0]=$urandom();
  endfunction
  task automatic arp_transaction(input byte unsigned h,output bit repeated_start);
    packet q;
    byte unsigned v,bytes[$];
    logic [7:0] field;
    bit lost;
    repeated_start=0;
    q=new(); q.address='h61; q.write=!h[0];
    if(h[0] && (!arp_query || (arp_command==3 && arp_resolved))) begin @(negedge scl); return; end
    acknowledge(1);
    if(h[0]) begin
      arp_query=0;
      q.meta=arp_command;
      bytes='{8'hc2,arp_command,8'hc3,8'd17};
      for(int j=15;j>=0;j--) bytes.push_back(udid[8*j+:8]);
      bytes.push_back(arp_valid?{address[6:0],1'b1}:8'hff);
      v=pec(bytes); bytes.push_back(v);
      for(int i=3;i<bytes.size();i++) begin
        q.data.push_back(bytes[i]);
        for(int j=7;j>=0;j--) begin
          sda_low=!bytes[i][j]; @(posedge scl);
          if(bytes[i][j] && sda===0) begin lost=1; break; end
          @(negedge scl);
        end
        if(lost) begin sda_low=0; q.code=3; break; end
        sda_low=0; @(posedge scl);
        if(sda!==0) break;
        @(negedge scl);
      end
    end else begin
      byte unsigned cmd;
      bit match;
      arp_query=0; bytes.push_back(h);
      read_octet(field); cmd=field; q.meta=cmd;
      bytes.push_back(cmd);
      if($isunknown(field) || (!(cmd inside {1,2,3,4}) &&
           (!arp_valid || cmd[7:1]!=address[6:0] || cmd[7:1]<8))) begin
          acknowledge(0); return;
        end
      if(cmd==3 && arp_resolved) begin acknowledge(0); return; end
      acknowledge(1);
      if(cmd==3 || (cmd>=16 && cmd[0])) begin
        arp_command=cmd; arp_query=1;
        forever begin
          @(sda);
          if(scl===1) begin repeated_start=sda===0; break; end
        end
        if(!repeated_start) arp_query=0;
      end else begin
        match=1;
        if(cmd==4) begin
          read_octet(field); bytes.push_back(field);
          acknowledge(field==17); if(field!=17) return;
          for(int j=15;j>=0;j--) begin
            read_octet(field); bytes.push_back(field); q.data.push_back(field);
            if(field!==udid[8*j+:8]) begin
              acknowledge(0); return;
            end
            acknowledge(1);
          end
          read_octet(field); v=field; bytes.push_back(v); q.data.push_back(v);
          match&=!$isunknown(field) && v[0] && v[7:1]>=9 && v[7:1]<120 &&
                 !(v[7:1] inside {12,7'h61});
          acknowledge(match);
          if(!match) return;
        end
        read_octet(field);
        if(field!==pec(bytes)) begin q.code=5; match=0; end
        acknowledge(match);
        if(match) case(cmd)
          1: arp_resolved=0;
          2: reset_arp_state();
          default: reset_arp_state();
          4: begin address=v[7:1]; arp_valid=1; arp_resolved=1; end
        endcase
      end
    end
    notify_request(q);
  endtask
  task automatic respond();
    packet q,r;
    do @(negedge sda); while(scl!==1);
    forever begin
      logic [7:0] address_byte,v;
      bit matched,rd,again;
      q=new(); again=0;
      read_octet(address_byte);
      rd=address_byte[0];
      if(ten_bit && address_byte!=={5'b11110,address[9:8],1'b1}) selected10=0;
      if(arp_enabled && address_byte[7:1]==7'h61) begin
        arp_transaction(address_byte,again);
        if(again) continue;
        return;
      end
      if(arp_enabled && !arp_valid) return;
      if(address_byte[7:3]==5'b00001) begin
        q.meta=address_byte; notify_request(q);
        wait(scl===0); @(posedge scl); @(negedge scl);
        wait(scl===1 && sda===0); continue;
      end
      matched=ten_bit?(address_byte[7:1]=={5'b11110,address[9:8]} && (!rd || selected10)):address_byte[7:1]==address[6:0];
      if(!matched) begin @(negedge scl); return; end
      if(ten_bit && !rd) begin
        acknowledge(1); read_octet(v); selected10=(v==address[7:0]);
        if(!selected10) begin @(negedge scl); return; end
      end
      q.address=address; q.write=!rd;
      @(negedge scl); scl_low=1;
      if(ticket_mode) request_reply(q,r); else next_reply(r);
      sda_low=!r.code[0];
      repeat(r.delay_cycles+1) @(posedge clk); scl_low=0;
      @(posedge scl); @(negedge scl); sda_low=0;
      if(r.code[0]) begin selected10=0; return; end
      fork
        begin
          if(rd) begin
            foreach(r.data[i]) begin
              sda_low=!r.data[i][7];
              hold_byte(r,i);
              for(int j=7;j>=0;j--) begin
                sda_low=!r.data[i][j]; @(posedge scl); @(negedge scl);
              end
              sda_low=0; @(posedge scl);
              q.data.push_back(r.data[i]&32'hff);
              q.side.push_back({31'b0,sda}); q.count++;
              if(sda!==0) break;
              @(negedge scl);
            end
          end else forever begin
            logic [31:0] policy;
            bit accept_byte;
            read_octet(v);
            policy=r.aux(q.data.size());
            accept_byte=(!r.count || q.data.size()<r.count) &&
                        !(byte_policy && policy[31]);
            @(negedge scl); sda_low=accept_byte;
            hold_byte(r,q.data.size());
            @(posedge scl);
            q.side.push_back({31'b0,sda});
            q.data.push_back(v); q.count++;
            @(negedge scl); sda_low=0;
            if(!accept_byte) begin q.code[1]=1; break; end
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
      scl_low=0; sda_low=0; notify_request(q);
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
      issued.delete(); answers.delete();
      if(flush_on_reset) discard_queued();
    end
  endtask

  longint unsigned last_ticket=0;
  task automatic notify_request(input packet q,input bit reactive=0);
    packet snapshot;
    last_ticket++;
    q.ticket=last_ticket; q.epoch=reset_epoch;
    q.needs_reply=reactive;
    snapshot=new q;
    if(reactive) issued[q.ticket]=snapshot;
    requests.put(snapshot);
  endtask
  function automatic void discard_queued();
    packet old;
    while(requests.try_get(old)) begin end
    while(replies.try_get(old)) begin end

  endfunction

  // Accept only the actual published handle from this interface and epoch.
  function automatic bit reply_to(input packet request,response);
    packet snapshot;
    longint unsigned key;
    if(request==null || response==null || rst_n!==1 || !ticket_mode) return 0;
    key=request.ticket;
    if(!request.needs_reply || request.epoch!=reset_epoch || !issued.exists(key) ||
       issued[key]!=request || answers.exists(key)) return 0;
    snapshot=new response;
    answers[key]=snapshot;
    issued.delete(key);
    ->answer_available;

    return 1;
  endfunction

  task automatic request_reply(input packet q,output packet r);
    notify_request(q,ticket_mode);
    if(!ticket_mode) begin next_reply(r); return; end
    while(!answers.exists(q.ticket)) @answer_available;
    r=answers[q.ticket];
    answers.delete(q.ticket);
  endtask
endinterface
