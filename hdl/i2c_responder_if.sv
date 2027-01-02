// SPDX-License-Identifier: Apache-2.0
package i2c_responder_pkg;
  timeunit 1ns; timeprecision 1ps;
  typedef enum {ORDINARY,GENERAL_CALL,DEVICE_ID_SELECT,DEVICE_ID_READ,START_BYTE,
                SMBUS_CLOCK_LOW_TIMEOUT,SMBUS_TARGET_STRETCH_TIMEOUT,HIGH_SPEED_MASTER_CODE} reserved_kind_t;
  class packet;
    reserved_kind_t reserved_kind;
    longint unsigned ticket;
    int unsigned epoch;
    bit needs_reply;
    bit [63:0] address;
    bit [31:0] id,meta,code;
    bit write;
    bit hs_mode;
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
  class smb_rule;
    i2c_service_types::smb_op_t op;
    bit use_pec;
    packet response;
  endclass
  class smb_context;
    smb_rule rule;
    byte unsigned prefix[$];
    int unsigned length;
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
  wire smbsus_n;
  bit smb_suspend_aware;
  wire smb_suspended=smb_suspend_aware && smbsus_n!==1'b1;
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
  bit hs_target_enabled,hs_mode_active;
  int unsigned hs_reply_cycles=10000;
  always @(posedge sda or negedge rst_n) begin
    if(rst_n!==1 || scl===1) hs_mode_active=0;
  end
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
    hs_mode_active=0;
  endtask


  bit smb_alias_enabled;
  bit [6:0] smb_alias_address;
  bit arp_enabled,arp_resolved,arp_valid,arp_query;
  bit [127:0] udid;
  bit [7:0] arp_command;
  bit arp_persistent,arp_has_default,arp_random_id;
  bit arp_fixed,arp_directed_only;
  bit [6:0] arp_default_addr;
  bit arp_stored_valid;
  bit [6:0] arp_stored_address;
  bit arp_assigned;
  virtual i2c_if arp_notify_bus;
  time arp_notify_bus_free,arp_notify_budget;
  bit arp_notify_pending,arp_notify_stop_seen,arp_notify_active;
  bit [6:0] arp_notify_address;
  longint unsigned arp_read_collisions,arp_notify_attempts;
  int unsigned arp_notify_status;

  function automatic bit configure_arp_collision_notify(input virtual i2c_if bus,
      input time bus_free,input time budget);
    if(running || bus==null || !bus_free || !budget || $isunknown({bus_free,budget})) return 0;
    arp_notify_bus=bus;
    arp_notify_bus_free=bus_free;
    arp_notify_budget=budget;
    return 1;
  endfunction

  // Drive only data bits here. A low receiver ACK is not a collision.
  task automatic send_target_octet(input logic [7:0] value,input bit assigned_read,
      output bit collision);
    collision=0;
    for(int j=7;j>=0;j--) begin
      sda_low=!value[j];
      @(posedge scl);
      if(assigned_read && value[j]===1'b1 && sda===1'b0) begin
        collision=1;
        arp_read_collisions++;
        if(arp_random_id) udid[31:0]=$urandom();
        if(arp_notify_bus!=null) begin
          arp_notify_address=address[6:0];
          arp_notify_stop_seen=0;
          arp_notify_pending=1;
        end
        return;
      end
      @(negedge scl);
    end
  endtask

  function automatic bit configure_fixed_arp(input logic [6:0] fixed_address,input bit discoverable);
    if(running || ten_bit || $isunknown(fixed_address) ||
       !(fixed_address inside {[7'h09:7'h77]}) || fixed_address inside {7'h0c,7'h61} ||
       udid[127:126]!=2'b00 || (smb_alias_enabled && fixed_address==smb_alias_address)) return 0;
    address={3'b0,fixed_address};
    arp_enabled=1;
    arp_valid=1;
    arp_resolved=0;
    arp_fixed=1;
    arp_directed_only=!discoverable;
    return 1;
  endfunction

  function automatic void reset_arp_state(input bit power_on=0);
    arp_resolved=0; arp_query=0;
    arp_command=0;
    if(arp_fixed) arp_valid=1;
    else if(arp_has_default) begin
      address={3'b0,arp_default_addr};
      arp_valid=1;
      arp_assigned=0;
    end else if(arp_persistent) begin
      if(power_on) begin
        arp_valid=arp_stored_valid;
        arp_assigned=arp_valid;
        if(arp_valid) address={3'b0,arp_stored_address};
      end
    end else begin
      arp_valid=0;
      arp_assigned=0;
    end
    if(arp_random_id && !arp_fixed && !arp_persistent && (!power_on || !arp_has_default))
      udid[31:0]=$urandom();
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
      if((cmd==3 && arp_resolved) ||
         (arp_directed_only && cmd!=={address[6:0],1'b1})) begin acknowledge(0); return; end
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
          match&=!$isunknown(field) && v[7:1]>=9 && v[7:1]<120 &&
                 !(v[7:1] inside {12,7'h61}) &&
                 (!arp_fixed || v[7:1]==address[6:0]) &&
                 (!smb_alias_enabled || v[7:1]!=smb_alias_address);
          acknowledge(match);
          if(!match) return;
        end
        read_octet(field);
        if(field!==pec(bytes)) begin q.code=5; match=0; end
        acknowledge(match);
        if(match) case(cmd)
          1: begin
            arp_resolved=0;
            arp_notify_pending=0;
          end
          2: reset_arp_state();
          default: reset_arp_state();
          4: begin
            address={3'b0,v[7:1]};
            arp_valid=1;
            arp_resolved=1;
            arp_assigned=!arp_fixed;
            if(arp_persistent) begin
              arp_stored_address=v[7:1];
              arp_stored_valid=1;
            end
          end
        endcase
      end
    end
    notify_request(q);
  endtask
  import i2c_service_types::*;
  bit smb_enabled,smb_host_notify;
  bit smb_arp_notify_enable;
  bit [127:0] smb_arp_notify_sources;
  longint unsigned smb_arp_notify_count=0;

  function automatic bit take_arp_notifications(output bit [127:0] sources,
                                                 output longint unsigned count);
    sources=smb_arp_notify_sources;
    count=smb_arp_notify_count;
    smb_arp_notify_sources='0;
    smb_arp_notify_count=0;
    return count!=0;
  endfunction
  bit smb_alert_pending,smb_alert_pec,smb_alert_low_bit;
  wire smbalert_drive_low=rst_n===1 && running && !smb_suspended && smb_enabled && !ten_bit &&
                          (!arp_enabled || arp_valid) && smb_alert_pending;
  int unsigned smb_reply_cycles=10000;
  int unsigned smb_max_block=255;
  smb_rule smb_commands[int];

  // Keep command-oriented SMBus framing distinct from raw storage pointers.
  function automatic void configure_smb_alias(input logic [6:0] alias_address);
    if(running || $isunknown(alias_address) || alias_address<9 || alias_address>=120 ||
       alias_address inside {7'h0c,7'h61})
      $fatal(1,"Invalid SMBus alias address");
    smb_alias_enabled=1;
    smb_alias_address=alias_address;
  endfunction
  function automatic bit smb_combined(smb_op_t op);
    return op inside {READ_BYTE,READ_WORD,READ_32,READ_64,PROCESS_CALL,BLOCK_READ,BLOCK_PROCESS_CALL};
  endfunction
  function automatic bit valid_smb_reply(smb_op_t op,packet r,int unsigned written);
    if(r==null) return 0;
    foreach(r.data[i]) if($isunknown(r.data[i]) || r.data[i]>255) return 0;
    case(op)
      QUICK_READ: return !r.data.size();
      READ_BYTE,RECEIVE_BYTE: return r.data.size()==1;
      READ_WORD,PROCESS_CALL: return r.data.size()==2;
      READ_32: return r.data.size()==4;
      READ_64: return r.data.size()==8;
      BLOCK_READ,BLOCK_PROCESS_CALL:
        return written+r.data.size()<=255 && written+r.data.size()<=smb_max_block;
      default: return 0;
    endcase
  endfunction
  // The slot above 255 handles an address-only read without a command.
  function automatic bit set_smb_command(smb_op_t op,byte unsigned cmd,
      bit use_pec,packet reply=null);
    smb_rule rule;
    int key;
    if(!(op inside {QUICK_READ,RECEIVE_BYTE,SEND_BYTE,WRITE_BYTE,WRITE_WORD,
         WRITE_32,READ_32,WRITE_64,READ_64,BLOCK_WRITE,READ_BYTE,READ_WORD,
         BLOCK_READ,PROCESS_CALL,BLOCK_PROCESS_CALL})) return 0;
    if(op==QUICK_READ && use_pec) return 0;
    key=op inside {RECEIVE_BYTE,QUICK_READ}?256:int'(cmd);
    rule=new(); rule.op=op; rule.use_pec=use_pec;
    if(reply!=null) begin
      if((smb_combined(op) || key==256) && !reply.code[0] &&
         !valid_smb_reply(op,reply,0)) return 0;
      rule.response=new reply;
    end else rule.response=new();
    smb_commands[key]=rule;
    return 1;
  endfunction

  // Called after sampling bit zero of the address byte. A combined
  // transaction carries its CRC input only across the immediate restart.
  task automatic smb_segment(input byte unsigned header,inout smb_context prior,
                             output bit again);
    packet q,r;
    smb_rule rule;
    byte unsigned crc_input[$],stream[$];
    int unsigned expected,written;
    bit rd,known_length,combined,final_nack;
    q=new(); rd=header[0]; q.address=header[7:1]; q.write=!rd;
    again=0; expected=0; written=0; known_length=0; combined=0; final_nack=0;
    @(negedge scl);
    if(rd) begin
      if(prior!=null) begin
        rule=prior.rule; crc_input=prior.prefix; written=prior.length;
        q.id=crc_input[1];
        for(int i=0;i<written;i++) q.mask.push_back(crc_input[crc_input.size()-written+i]);
      end else if(smb_commands.exists(256)) rule=smb_commands[256];
      if(rule==null) begin q.code=2; notify_request(q); return; end
      q.meta=rule.op;
      scl_low=1;
      if(ticket_mode && rule.op!=QUICK_READ) begin
        notify_request(q,1);
        if(smb_reply_cycles) begin
          fork begin
            fork
              begin while(!answers.exists(q.ticket)) @answer_available; end
              repeat(smb_reply_cycles) @(posedge clk);
            join_any
            disable fork;
          end join
        end else while(!answers.exists(q.ticket)) @answer_available;
        if(!answers.exists(q.ticket)) begin
          issued.delete(q.ticket); q.code=6; scl_low=0; notify_request(q); return;
        end
        r=answers[q.ticket]; answers.delete(q.ticket);
      end
      else r=rule.response;
      if(r.code[0] || !valid_smb_reply(rule.op,r,written)) begin
        q.code=r.code[0]?2:1; scl_low=0; notify_request(q); return;
      end
      crc_input.push_back(header);
      if(rule.op inside {BLOCK_READ,BLOCK_PROCESS_CALL}) stream.push_back(r.data.size());
      foreach(r.data[i]) stream.push_back(r.data[i][7:0]);
      foreach(stream[i]) crc_input.push_back(stream[i]);
      if(rule.use_pec) stream.push_back(pec(crc_input));
      sda_low=1; repeat(r.delay_cycles+1) @(posedge clk); scl_low=0;
    end else begin
      sda_low=1; crc_input.push_back(header);
    end
    prior=null;
    @(posedge scl); @(negedge scl); sda_low=0;
    fork begin
      fork
        begin
          if(rd) begin
            foreach(stream[i]) begin
              bit collision;
              sda_low=!stream[i][7]; hold_byte(r,i);
              send_target_octet(stream[i],arp_enabled && arp_assigned &&
                                header[7:1]==address[6:0],collision);
              if(collision) begin q.code=3; break; end
              sda_low=0; @(posedge scl);
              q.data.push_back(stream[i]); q.count++; q.side.push_back({31'b0,sda});
              if(sda!==0) begin
                final_nack=sda===1 && i+1==stream.size();
                if(!final_nack) q.code=2;
                break;
              end
              @(negedge scl);
            end
          end else forever begin
            logic [7:0] v;
            logic [31:0] policy;
            bit is_crc;
            int index;
            read_octet(v); index=q.count; is_crc=0;
            if($isunknown(v)) q.code=1;
            else if(!index) begin
              q.id=v;
              if(smb_host_notify && header==8'h10) begin
                rule=new(); rule.op=HOST_NOTIFY; r=new();
                q.meta=HOST_NOTIFY; q.id=v[7:1]; written=2; expected=3; known_length=1;
                if(v[0]) q.code=1;
              end else if(!smb_commands.exists(v)) q.code=2;
              else begin
                rule=smb_commands[v]; r=rule.response; q.meta=rule.op;
                known_length=1; combined=smb_combined(rule.op);
                case(rule.op)
                  WRITE_BYTE: written=1;
                  WRITE_32: written=4;
                  WRITE_64: written=8;
                  WRITE_WORD,PROCESS_CALL: written=2;
                  BLOCK_WRITE,BLOCK_PROCESS_CALL: known_length=0;
                  default: written=0;
                endcase
                expected=1+written;
                if(!combined && r.code[0]) q.code=2;
              end
            end else if(!known_length) begin
              written=v; expected=2+written; known_length=1;
              if(written>smb_max_block) q.code=1;
            end else if(index>=expected) begin
              is_crc=index==expected && !combined && rule.use_pec;
              if(!is_crc) q.code=1;
              else if(v!==pec(crc_input)) q.code=5;
            end
            if(!is_crc) crc_input.push_back(v);
            if(r!=null && byte_policy) begin
              policy=r.aux(index);
              if(policy[31] && !q.code) q.code=2;
            end
            @(negedge scl); sda_low=!q.code;
            if(r!=null) hold_byte(r,index);
            @(posedge scl);
            q.data.push_back(v); q.count++; q.side.push_back({31'b0,sda});
            @(negedge scl); sda_low=0;
            if(q.code) break;
          end
          wait(1'b0);
        end
        begin
          forever begin
            @(sda);
            if(scl===1) begin again=sda===0; break; end
          end
        end
      join_any
      disable fork;
    end join
    scl_low=0; sda_low=0;
    if(!q.code) begin
      if(rd) begin
        if(stream.size() && !final_nack) q.code=1;
      end else if(!q.count) begin
        q.meta=QUICK_WRITE;
        if(smb_host_notify && header==8'h10) q.code=1;
      end
      else if(!known_length || q.count!=expected+int'(!combined && rule.use_pec)) q.code=1;
      else if(combined) begin
        if(!again) q.code=1;
        else begin
          prior=new(); prior.rule=rule; prior.prefix=crc_input; prior.length=written;
        end
      end
    end
    if(!q.code && !again && smb_arp_notify_enable && header==8'h10 &&
       q.meta==HOST_NOTIFY && q.id inside {[8:119]} &&
       q.data.size()==3 && q.data[1]===0 && q.data[2]===0) begin
      smb_arp_notify_sources[q.id[6:0]]=1;
      smb_arp_notify_count++;
    end
    notify_request(q);
  endtask

  // Each contender releases SDA as soon as it loses arbitration.
  task automatic smb_alert_response();
    packet q;
    byte unsigned frame[$],crc_input[$];
    q=new(); q.meta=ALERT_RESPONSE; q.address=address; q.write=0;
    frame.push_back({address[6:0],smb_alert_low_bit});
    crc_input='{8'h19,frame[0]};
    if(smb_alert_pec) frame.push_back(pec(crc_input));
    acknowledge(1);
    foreach(frame[i]) begin
      for(int j=7;j>=0;j--) begin
        sda_low=!frame[i][j]; @(posedge scl);
        if(sda!==frame[i][j]) begin
          sda_low=0; q.code=3; notify_request(q); return;
        end
        @(negedge scl);
      end
      sda_low=0; @(posedge scl);
      q.data.push_back(frame[i]); q.count++; q.side.push_back({31'b0,sda});
      if(sda===1) begin
        if(i+1==frame.size()) smb_alert_pending=0;
        else q.code=2;
        notify_request(q); return;
      end
      if(sda!==0) begin q.code=1; notify_request(q); return; end
      @(negedge scl);
    end
    q.code=1; notify_request(q);
  endtask

  // Optional register or STOP-programmed page target.
  typedef longint unsigned pointer_t;
  logic [7:0] storage[pointer_t];
  logic [7:0] storage_fill=8'hff;
  bit storage_enabled,storage_on_stop,storage_lsb_first,storage_protected;
  int unsigned pointer_bytes,storage_wait_cycles;
  pointer_t storage_capacity,page_bytes,storage_pointer;
  realtime program_ns=0,busy_until=0;
  longint unsigned storage_reads,storage_writes,busy_nacks,discarded_pages;

  function automatic void configure_storage(input int unsigned width_bytes,
      input pointer_t capacity,input pointer_t page=0,
      input bit on_stop=0,input realtime write_ns=0,input bit lsb_first=0);
    if(running || width_bytes<1 || width_bytes>4 || !capacity ||
       capacity>(64'd1<<(8*width_bytes)) || page>capacity ||
       write_ns<0 || (!on_stop && write_ns!=0))
      $fatal(1,"Invalid I2C storage geometry or timing");
    if(page!=0) begin
      if(capacity%page!=0) $fatal(1,"I2C pages must divide capacity");
    end
    storage_enabled=1; storage_capacity=capacity; pointer_bytes=width_bytes;
    page_bytes=page; storage_on_stop=on_stop; program_ns=write_ns;
    storage_pointer=0; storage_lsb_first=lsb_first;
  endfunction

  function automatic pointer_t advance_pointer(input pointer_t ptr,input bit writing);
    if(writing && page_bytes!=0) begin
      if(ptr%page_bytes==page_bytes-1) return ptr-(page_bytes-1);
    end
    return (ptr+1==storage_capacity)?0:ptr+1;
  endfunction

  task automatic storage_hold();
    if(storage_wait_cycles) begin
      scl_low=1;
      repeat(storage_wait_cycles) @(posedge clk);
      scl_low=0;
    end
  endtask

  // Enter on the rising edge of the last address bit. Preserve the
  // existing repeated START handoff to the common address decoder.
  task automatic storage_segment(input packet q,output bit again);
    logic [7:0] staged[pointer_t];
    pointer_t candidate,write_base;
    int unsigned received;
    bit restart;
    restart=0; again=0; candidate=0; received=0; write_base=storage_pointer;
    if($realtime<busy_until) begin
      busy_nacks++; q.code[0]=1;
      acknowledge(0); notify_request(q); return;
    end
    @(negedge scl); sda_low=1;
    if(!hs_mode_active) storage_hold();
    @(posedge scl); @(negedge scl); sda_low=0;
    if(hs_mode_active && q.write) storage_hold();
    fork begin
      fork
        begin
          logic [7:0] v;
          bit accept_byte,is_pointer,collision;
          if(q.write) forever begin
            read_octet(v);
            is_pointer=received<pointer_bytes;
            accept_byte=!$isunknown(v);
            if(is_pointer) begin
              if(storage_lsb_first) candidate|=pointer_t'(v)<<(8*received);
              else candidate=(candidate<<8)|pointer_t'(v);
              if(received+1==pointer_bytes && candidate>=storage_capacity) accept_byte=0;
            end else if(storage_protected) accept_byte=0;
            @(negedge scl); sda_low=accept_byte;
            if(!hs_mode_active) storage_hold();
            @(posedge scl);
            q.data.push_back(v); q.side.push_back({31'b0,sda}); q.count++;
            if(accept_byte) begin
              if(is_pointer) begin
                received++;
                if(received==pointer_bytes) begin
                  storage_pointer=candidate; write_base=candidate;
                end
              end else begin
                if(storage_on_stop) staged[storage_pointer]=v;
                else begin storage[storage_pointer]=v; storage_writes++; end
                storage_pointer=advance_pointer(storage_pointer,1);
              end
            end else q.code[1]=1;
            @(negedge scl); sda_low=0;
            if(!accept_byte) break;
            if(hs_mode_active) storage_hold();
          end else forever begin
            v=storage.exists(storage_pointer)?storage[storage_pointer]:storage_fill;
            sda_low=!v[7]; storage_hold();
            send_target_octet(v,arp_enabled && arp_assigned,collision);
            if(collision) begin q.code=3; break; end
            sda_low=0; @(posedge scl);
            q.data.push_back(v); q.side.push_back({31'b0,sda}); q.count++;
            storage_pointer=advance_pointer(storage_pointer,0); storage_reads++;
            if(sda!==0) break;
            @(negedge scl);
          end
          wait(1'b0);
        end
        forever begin
          @(sda);
          if(scl===1 && !$isunknown(sda)) begin restart=!sda; break; end
        end
      join_any
      disable fork;
    end join
    scl_low=0; sda_low=0; again=restart;
    if(received && received<pointer_bytes) q.code[2]=1;
    if(staged.num()) begin
      if(restart) begin
        discarded_pages++; q.code[3]=1; storage_pointer=write_base;
      end else if(rst_n===1) begin
        foreach(staged[k]) begin storage[k]=staged[k]; storage_writes++; end
        busy_until=$realtime+program_ns;
      end
    end
    notify_request(q);
  endtask

  bit general_reset_enable,general_program_enable;
  bit general_hw_address_valid;
  bit [6:0] general_hw_address;
  int unsigned general_hw_limits[bit [6:0]];
  int unsigned general_resets,general_address_updates;
  bit device_id_enabled;
  logic [23:0] device_id_value;

  function automatic bit configure_general_call(input bit reset_enable,program_enable,
      input int hw_address=-1);
    if(running || $isunknown(hw_address) ||
       (hw_address!=-1 && !(hw_address inside {[8:119]}))) return 0;
    general_reset_enable=reset_enable; general_program_enable=program_enable;
    general_hw_address_valid=hw_address!=-1;
    general_hw_address=hw_address[6:0];
    return 1;
  endfunction

  function automatic bit allow_hardware_general_call(input bit [6:0] controller_address,
      input int unsigned max_payload=0);
    if(running || !(controller_address inside {[8:119]}) || $isunknown(max_payload)) return 0;
    general_hw_limits[controller_address]=max_payload;
    return 1;
  endfunction

  function automatic bit configure_device_id(input logic [11:0] manufacturer,
      input logic [8:0] part,input logic [2:0] revision);
    if(running || ten_bit || $isunknown({manufacturer,part,revision})) return 0;
    device_id_value={manufacturer,part,revision};
    device_id_enabled=1;
    return 1;
  endfunction

  function automatic void apply_general_call(input logic [7:0] command);
    if(command==8'h06) begin
      selected10=0; smb_alert_pending=0;
      storage_pointer=0; busy_until=0; arp_query=0;
      general_resets++;
    end
    if(general_hw_address_valid && !(arp_enabled && arp_fixed)) begin
      address={3'b0,general_hw_address};
      if(arp_enabled) begin arp_valid=1; arp_resolved=0; arp_assigned=0; end
      general_address_updates++;
    end
  endfunction

  task automatic general_call_segment(output bit again);
    packet q;
    bit accepted,hardware;
    int unsigned limit;
    logic [7:0] field;
    q=new(); q.reserved_kind=GENERAL_CALL; q.write=1;
    again=0;
    acknowledge(1);
    fork begin
      fork
        begin
          read_octet(field);
          q.meta=field; q.data.push_back(field); q.count++;
          hardware=field[0]===1 && !$isunknown(field);
          if(hardware) accepted=general_hw_limits.exists(field[7:1]);
          else accepted=(field===8'h06 && general_reset_enable) ||
                        (field===8'h04 && general_program_enable);
          q.side.push_back(accepted?0:1);
          if(!accepted) q.code[1]=1;
          acknowledge(accepted);
          if(accepted && !hardware) apply_general_call(field);
          if(accepted && hardware) begin
            limit=general_hw_limits[field[7:1]];
            forever begin
              read_octet(field);
              accepted=!$isunknown(field) && (!limit || q.count<=limit);
              q.data.push_back(field); q.count++; q.side.push_back(accepted?0:1);
              if(!accepted) q.code[1]=1;
              acknowledge(accepted);
              if(!accepted) break;
            end
          end
          wait(1'b0);
        end
        forever begin
          @(sda);
          if(scl===1 && !$isunknown(sda)) begin again=sda===0; break; end
        end
      join_any
      disable fork;
    end join
    sda_low=0;
    if(!q.count) q.code[2]=1;
    notify_request(q);
  endtask

  task automatic device_id_segment(input bit rd,selected,output bit again,selected_next);
    packet q;
    logic [7:0] field;
    q=new(); q.address=address; q.write=!rd;
    q.reserved_kind=rd?DEVICE_ID_READ:DEVICE_ID_SELECT;
    again=0; selected_next=0;
    if(rd && !selected) begin acknowledge(0); return; end
    acknowledge(1);
    fork begin
      fork
        begin
          if(!rd) begin
            read_octet(field);
            selected_next=field[7:1]===address[6:0] && !$isunknown(field[7:1]);
            if(!selected_next) q.code[1]=1;
            q.data.push_back(field); q.count=1; q.side.push_back(selected_next?0:1);
            acknowledge(selected_next);
            read_octet(field);
            selected_next=0; q.code[2]=1;
            acknowledge(0);
          end else begin
            int index;
            index=2;
            forever begin
              field=device_id_value[8*index+:8];
              for(int i=7;i>=0;i--) begin
                sda_low=!field[i]; @(posedge scl); @(negedge scl);
              end
              sda_low=0; @(posedge scl);
              q.data.push_back(field); q.side.push_back({31'b0,sda}); q.count++;
              if(sda!==0) break;
              @(negedge scl); index=index?index-1:2;
            end
          end
          wait(1'b0);
        end
        forever begin
          @(sda);
          if(scl===1 && !$isunknown(sda)) begin again=sda===0; break; end
        end
      join_any
      disable fork;
    end join
    sda_low=0; selected_next=selected_next && again;
    if(!q.count) q.code[2]=1;
    notify_request(q);
  endtask

  // In Hs mode, a policy that is not yet available can be fetched during
  // the LOW interval after the address ACK, without stretching the ACK bit.
  task automatic hs_address_reply(input packet q,input bit rd,output packet r,output bit accepted);
    bit deferred,ready;
    logic [31:0] first_policy;
    @(negedge scl);
    deferred=ticket_mode;
    if(!ticket_mode) begin
      if(replies.try_get(r)) deferred=0;
      else if(blocking_reply) deferred=1;
      else r=new();
    end
    accepted=deferred?1:!r.code[0];
    sda_low=accepted;
    @(posedge scl); @(negedge scl); sda_low=0;
    if(!accepted) return;
    scl_low=1;
    if(deferred) begin
      ready=0;
      fork begin
        fork
          begin request_reply(q,r); ready=1; end
          if(hs_reply_cycles) repeat(hs_reply_cycles) @(posedge clk);
          else wait(1'b0);
        join_any
        disable fork;
      end join
      if(!ready) begin
        if(ticket_mode) begin issued.delete(q.ticket); answers.delete(q.ticket); end
        q.code=6;
        r=new(); r.code[0]=1;
      end
    end
    if(r.code[0]) begin
      if(!q.code) q.code[0]=1;
    end else begin
      repeat(r.delay_cycles) @(posedge clk);
      if(rd && r.data.size()) begin
        sda_low=!r.data[0][7];
        first_policy=r.aux(0);
        if(byte_policy) repeat(first_policy[30:0]) @(posedge clk);
      end
    end
    scl_low=0;
  endtask

  task automatic respond();
    packet q,r;
    smb_context prior;
    bit device_selected;
    do @(negedge sda); while(scl!==1);
    forever begin
      logic [7:0] address_byte,v;
      bit matched,rd,again,selected_id;
      q=new(); again=0;
      q.hs_mode=hs_mode_active;
      read_octet(address_byte);
      rd=address_byte[0];
      selected_id=device_selected; device_selected=0;
      if(address_byte===8'h01) begin
        prior=null; selected10=0;
        q.reserved_kind=START_BYTE; q.meta=address_byte;
        @(negedge scl); sda_low=0; @(posedge scl);
        q.side.push_back({31'b0,sda});
        if(sda!==1) q.code[0]=1;
        @(negedge scl);
        forever begin
          @(sda);
          if(scl===1 && !$isunknown(sda)) begin again=sda===0; break; end
        end
        if(!again) q.code[2]=1;
        notify_request(q);
        if(again) continue;
        return;
      end
      if(hs_target_enabled && !hs_mode_active && address_byte[7:3]===5'b00001) begin
        prior=null; selected10=0;
        q.reserved_kind=HIGH_SPEED_MASTER_CODE; q.meta=address_byte;
        @(negedge scl); sda_low=0; @(posedge scl);
        q.side.push_back({31'b0,sda});
        if(sda!==1) q.code[0]=1;
        @(negedge scl);
        forever begin
          @(sda);
          if(scl===1 && !$isunknown(sda)) begin again=sda===0; break; end
        end
        if(!again) q.code[2]=1;
        hs_mode_active=again && !q.code;
        notify_request(q);
        if(hs_mode_active) continue;
        return;
      end
      if(address_byte===8'h00 && (general_reset_enable || general_program_enable ||
                                  general_hw_limits.num())) begin
        prior=null; selected10=0;
        general_call_segment(again);
        if(again) continue;
        return;
      end
      if(device_id_enabled && !ten_bit && (!arp_enabled || arp_valid) &&
         address_byte inside {8'hf8,8'hf9}) begin
        prior=null; selected10=0;
        device_id_segment(rd,selected_id,again,device_selected);
        if(again) continue;
        return;
      end
      if(ten_bit && address_byte!=={5'b11110,address[9:8],1'b1}) selected10=0;
      if(!hs_mode_active && arp_enabled && address_byte[7:1]==7'h61) begin
        prior=null;
        arp_transaction(address_byte,again);
        if(again) continue;
        return;
      end
      if(!hs_mode_active && smb_enabled && !ten_bit && smb_host_notify && address_byte==8'h10) begin
        prior=null;
        smb_segment(address_byte,prior,again);
        if(again) continue;
        return;
      end
      if(!hs_mode_active && smb_alias_enabled && address_byte[7:1]===smb_alias_address) begin
        // Keep a combined SMBus request only across its own repeated START.
        smb_segment(address_byte,prior,again);
        if(again) continue;
        return;
      end
      if(smb_alias_enabled) prior=null;
      if(arp_enabled && !arp_valid) return;
      if(!hs_mode_active && smb_enabled && !ten_bit && address_byte[7:1]==7'h0c) begin
        if(rd && smbalert_drive_low) smb_alert_response();
        return;
      end
      if(!hs_mode_active && address_byte[7:3]==5'b00001) begin
        q.meta=address_byte; notify_request(q);
        wait(scl===0); @(posedge scl); @(negedge scl);
        // A master-code NACK can be followed by a repeated START or STOP.
        forever begin
          @(sda);
          if(scl===1 && sda===1) return;
          if(scl===1 && sda===0) break;
        end
        continue;
      end
      matched=ten_bit?(address_byte[7:1]=={5'b11110,address[9:8]} && (!rd || selected10)):address_byte[7:1]==address[6:0];
      if(!matched) begin @(negedge scl); return; end
      if(!hs_mode_active && smb_enabled && !ten_bit && !storage_enabled) begin
        smb_segment(address_byte,prior,again);
        if(again) continue;
        return;
      end
      if(ten_bit && !rd) begin
        acknowledge(1); read_octet(v); selected10=(v==address[7:0]);
        if(!selected10) begin @(negedge scl); return; end
      end
      q.address=address; q.write=!rd;
      if(storage_enabled) begin
        storage_segment(q,again);
        if(again) continue;
        selected10=0; return;
      end
      if(q.hs_mode) begin
        bit accepted;
        hs_address_reply(q,rd,r,accepted);
        if(!accepted) begin q.code[0]=1; notify_request(q); selected10=0; return; end
      end else begin
        @(negedge scl); scl_low=1;
        if(ticket_mode) request_reply(q,r); else next_reply(r);
        sda_low=!r.code[0];
        repeat(r.delay_cycles+1) @(posedge clk); scl_low=0;
        @(posedge scl); @(negedge scl); sda_low=0;
        if(r.code[0]) begin selected10=0; return; end
      end
      fork
        begin
          if(rd) begin
            if(!r.code[0]) foreach(r.data[i]) begin
              bit collision;
              sda_low=!r.data[i][7];
              if(!q.hs_mode || i) hold_byte(r,i);
              send_target_octet(r.data[i][7:0],arp_enabled && arp_assigned,collision);
              if(collision) begin q.code=3; break; end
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
            accept_byte=!r.code[0] && (!r.count || q.data.size()<r.count) &&
                        !(byte_policy && policy[31]);
            @(negedge scl); sda_low=accept_byte;
            if(!q.hs_mode) hold_byte(r,q.data.size());
            @(posedge scl);
            q.side.push_back({31'b0,sda});
            q.data.push_back(v); q.count++;
            @(negedge scl); sda_low=0;
            if(!accept_byte) begin q.code[1]=1; break; end
            if(q.hs_mode) hold_byte(r,q.data.size()-1);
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


  // Clock-low timeout applies to the resolved bus, including local stretching.
  // A zero limit leaves ordinary I2C and legacy SMBus timing unchanged.
  time smb_clock_low_timeout=0;
  longint unsigned smb_clock_low_timeouts=0;
  time smb_target_stretch_limit=0;
  longint unsigned smb_target_stretch_timeouts=0;

  task automatic wait_clock_low_timeout();
    bit expired;
    forever begin
      wait(scl===1'b0);
      expired=0;
      fork begin
        fork
          wait(scl!==1'b0);
          begin
            #(smb_clock_low_timeout);
            #0;
            expired=scl===1'b0;
          end
        join_any
        disable fork;
      end join
      if(expired) return;
    end
  endtask

  task automatic wait_message_edge(input bit stop);
    logic previous;
    previous=sda;
    forever begin
      @(sda);
      if(scl===1'b1 && previous===!stop && sda===stop) return;
      previous=sda;
    end
  endtask

  task automatic serve_arp_collision_notify();
    forever begin
      bit bus_free;
      int unsigned status;
      wait(arp_notify_pending && arp_notify_stop_seen);
      arp_notify_stop_seen=0;
      if(scl!==1'b1 || sda!==1'b1) continue;
      bus_free=0;
      fork begin
        fork
          begin #(arp_notify_bus_free); bus_free=1; end
          wait(scl!==1'b1 || sda!==1'b1 || !arp_notify_pending);
        join_any
        disable fork;
      end join
      if(!bus_free || scl!==1'b1 || sda!==1'b1 || !arp_notify_pending) continue;
      arp_notify_pending=0;
      arp_notify_active=1;
      arp_notify_attempts++;
      arp_notify_bus.notify_arp_controller(arp_notify_address,arp_notify_budget,status);
      arp_notify_status=status;
      arp_notify_active=0;
    end
  endtask

  // Charge only this target's driven intervals. The controller can be
  // driving SCL low at the same time, so this is an upper bound.
  task automatic wait_target_stretch_timeout();
    realtime remaining, started;
    bit expired;
    forever begin
      wait_message_edge(0);
      remaining=smb_target_stretch_limit;
      expired=0;
      fork begin
        fork
          wait_message_edge(1);
          begin
            forever begin
              wait(scl_low===1'b1);
              started=$realtime;
              fork begin
                fork
                  wait(scl_low!==1'b1);
                  begin
                    #(remaining);
                    #0;
                    expired=scl_low===1'b1;
                  end
                join_any
                disable fork;
              end join
              if(expired) break;
              remaining-=$realtime-started;
              if(remaining<0) remaining=0;
            end
          end
        join_any
        disable fork;
      end join
      if(expired) return;
    end
  endtask

  function automatic void invalidate_tickets();
    reset_epoch++;
    issued.delete();
    answers.delete();
  endfunction

  task automatic serve();
    if(running) $fatal(1,"Responder already active");
    if(hs_target_enabled && smb_enabled && smb_host_notify)
      $fatal(1,"I2C High-speed master codes overlap SMBus Host Notify at 08h");
    if(storage_enabled && (blocking_reply || (ticket_mode && !smb_alias_enabled)))
      $fatal(1,"I2C storage owns core replies. Tickets require an SMBus alias");
    if(arp_enabled && ten_bit)
      $fatal(1,"SMBus ARP requires seven-bit addressing");
    if(arp_enabled && ((arp_persistent && (arp_has_default || arp_fixed || arp_random_id)) ||
                      (arp_fixed && (arp_has_default || arp_random_id))))
      $fatal(1,"Incompatible SMBus ARP address or UDID configuration");
    if(arp_enabled && arp_has_default &&
       (!(arp_default_addr inside {[7'h09:7'h77]}) || arp_default_addr inside {7'h0c,7'h61}))
      $fatal(1,"Invalid SMBus ARP default target address");
    if(storage_enabled && smb_enabled && (ten_bit || (!smb_alias_enabled && smb_commands.num())))
      $fatal(1,"Configure a seven-bit SMBus alias for storage plus SMBus commands");
    if(smb_alias_enabled &&
       (!storage_enabled || !smb_enabled || ten_bit ||
        ((!arp_enabled || arp_valid) && address[6:0]==smb_alias_address) ||
        (arp_enabled && arp_has_default && arp_default_addr==smb_alias_address)))
      $fatal(1,"SMBus alias conflicts with responder configuration");
    if(general_hw_address_valid && (ten_bit ||
       (smb_alias_enabled && smb_alias_address==general_hw_address)))
      $fatal(1,"I2C General Call hardware address conflicts with configuration");
    if(device_id_enabled && ten_bit) $fatal(1,"I2C Device ID requires seven-bit addressing");
    if((smb_clock_low_timeout || smb_target_stretch_limit) && !smb_enabled && !arp_enabled)
      $fatal(1,"SMBus timing limits require SMBus or ARP mode");
    if(arp_notify_bus!=null) begin
      if(!arp_enabled || arp_fixed)
        $fatal(1,"Collision notification requires assignable SMBus ARP addressing");
      arp_notify_bus.scl_low=0;
      arp_notify_bus.sda_low=0;
    end
    if(arp_enabled) begin
      bit initially_valid;
      bit [9:0] initial_address;
      initially_valid=arp_valid;
      initial_address=address;
      if(arp_persistent) begin
        arp_stored_valid=initially_valid;
        arp_stored_address=initial_address[6:0];
      end
      reset_arp_state(1);
      if(initially_valid && !arp_persistent) begin
        address=initial_address;
        arp_valid=1;
        arp_assigned=!arp_fixed;
      end
    end
    running=1;
    idle();
    forever begin
      wait(rst_n===1);
      while(rst_n===1) begin
        bit clock_timeout,stretch_timeout;
        wait(!smb_suspended || rst_n!==1);
        if(rst_n!==1) break;
        clock_timeout=0; stretch_timeout=0;
        fork
          begin forever respond(); end
          wait(rst_n!==1 || smb_suspended);
          begin
            if(arp_notify_bus!=null) forever begin
              wait_message_edge(1);
              if(arp_notify_pending) arp_notify_stop_seen=1;
            end else wait(1'b0);
          end
          begin
            if(arp_notify_bus!=null) serve_arp_collision_notify();
            else wait(1'b0);
          end
          begin
            if(smb_clock_low_timeout) begin
              wait_clock_low_timeout();
              clock_timeout=1;
            end else wait(1'b0);
          end
          begin
            if(smb_target_stretch_limit) begin
              wait_target_stretch_timeout();
              stretch_timeout=1;
            end else wait(1'b0);
          end
        join_any
        disable fork;
        idle();
        if(arp_notify_active) begin
          arp_notify_bus.scl_low=0;
          arp_notify_bus.sda_low=0;
          if(rst_n!==1) arp_notify_status=4;
          else if(smb_suspended) arp_notify_status=SMB_STATUS_SUSPENDED;
          else arp_notify_status=6;
          arp_notify_active=0;
        end
        if(rst_n===1 && smb_suspended) begin
          arp_query=0;
          arp_notify_stop_seen=0;
          invalidate_tickets();
        end else if(rst_n===1 && (clock_timeout || stretch_timeout)) begin
          packet notice;
          invalidate_tickets();
          notice=new();
          if(stretch_timeout) begin
            smb_target_stretch_timeouts++;
            notice.reserved_kind=SMBUS_TARGET_STRETCH_TIMEOUT;
          end else begin
            smb_clock_low_timeouts++;
            notice.reserved_kind=SMBUS_CLOCK_LOW_TIMEOUT;
          end
          notice.address=address;
          notice.code=6;
          notify_request(notice);
          wait(scl!==1'b0 || rst_n!==1 || smb_suspended);
        end
      end
      idle();
      smb_alert_pending=0;
      if(arp_enabled) reset_arp_state(1);
      arp_notify_pending=0;
      arp_notify_stop_seen=0;
      smb_arp_notify_sources='0; smb_arp_notify_count=0;
      storage_pointer=0; busy_until=0; general_resets=0; general_address_updates=0;
      smb_clock_low_timeouts=0; smb_target_stretch_timeouts=0;
      invalidate_tickets();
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
