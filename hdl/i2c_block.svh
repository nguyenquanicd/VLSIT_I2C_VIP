// SPDX-License-Identifier: Apache-2.0
task automatic put_checked(input bit [7:0] value,output int unsigned err,
    input bit strict_lines=0,input smb_clock_plan plan=null);
  logic q;
  err=0;
  for(int i=7;i>=0;i--) begin
    start_clocked_bit(value[i],q,plan);
    if(strict_lines && ($isunknown(q) || (!value[i] && q!==0))) begin err=5; return; end
    if(value[i] && q!==1) begin err=3; return; end
    finish_clocked_bit();
  end
  start_clocked_bit(1,q,plan);
  finish_clocked_bit(1);
  if(plan!=null) plan.used=0;
  if(strict_lines && $isunknown(q)) err=5;
  else if(q!==0) err=2;
endtask

task automatic transfer_block(
  input int unsigned addr, ten_bit, read_count,
  inout logic [31:0] words[$],
  input logic [31:0] masks[$],
  output logic [31:0] responses[$],
  output int unsigned status
);
  status=0; responses.delete();
  begin : execute_block
  logic ack;
  int n;
  n=words.size();
  if(addr>(ten_bit?1023:127) || read_count>n) begin status=1; return; end
  sda_low=0; scl_low=0; wait_high();
  if(sda!==1) begin status=3; return; end
  sda_low=1; tick(); scl_low=1;
  if(ten_bit) begin
    put_checked({5'b11110,addr[9:8],1'b0},status);
    if(!status) put_checked(addr[7:0],status);
  end else put_checked({addr[6:0],read_count>0 && read_count==n},status);
  for(int i=0;i<n-read_count && !status;i++) put_checked(words[i][7:0],status);
  if(!status && read_count && (ten_bit || n>read_count)) begin
    sda_low=0; tick(); scl_low=0; wait_high();
    if(sda!==1) status=3;
    else begin
      sda_low=1; tick(); scl_low=1;
      if(ten_bit) put_checked({5'b11110,addr[9:8],1'b1},status);
      else put_checked({addr[6:0],1'b1},status);
    end
  end
  for(int j=n-read_count;j<n && !status;j++) begin
    words[j]=0;
    for(int k=7;k>=0;k--) cycle_bit(1,words[j][k]);
    cycle_bit(j==n-1,ack);
  end
  if(status!=3) begin sda_low=1; tick(); scl_low=0; wait_high(); end
  sda_low=0; scl_low=0; tick();
  end
endtask


task automatic clear_bus(output bit released);
  sda_low=0; scl_low=0; wait_high();
  repeat(9) begin
    if(sda===1) break;
    scl_low=1; tick(); scl_low=0; wait_high();
  end
  scl_low=1; tick(); sda_low=1; tick(); scl_low=0; wait_high();
  sda_low=0; tick(); released=sda===1;
endtask


// Explicit recovery for a quiesced bus. Count pulses separately from STOP.
task automatic clear_bus_bounded(input int unsigned budget,
    output bit released, output int unsigned pulses, status);
  bit clock_wait, finished;
  released=0;
  pulses=0;
  status=1;
  if (!budget || !phase_ticks || $isunknown({budget,phase_ticks})) return;

  scl_low=0;
  sda_low=0;
  if (rst_n!==1'b1) begin status=6; return; end

  // Outputs belong to this call until one terminal condition wins.
  fork begin
    fork
      begin
        clock_wait=1;
        wait_high();
        clock_wait=0;
        if (sda===1) status=0;
        else begin
          while (pulses<9 && sda===0) begin
            scl_low=1;
            tick();
            clock_wait=1;
            scl_low=0;
            wait_high();
            clock_wait=0;
            pulses++;
          end
          if (sda!==1) status=sda===0?2:5;
          else begin
            // Pull SDA down during SCL low, then release to make STOP.
            scl_low=1;
            tick();
            sda_low=1;
            tick();
            clock_wait=1;
            scl_low=0;
            wait_high();
            clock_wait=0;
            sda_low=0;
            tick();
            if ($isunknown({scl,sda})) status=5;
            else if (!scl) status=7;
            else status=sda?0:2;
          end
        end
        finished=1;
      end
      begin
        repeat (budget) @(posedge clk);
      end
      begin
        wait (rst_n!==1'b1);
      end
    join_any
    disable fork;
  end join
  if (rst_n!==1'b1) status=6;
  else if (!finished) begin
    if (clock_wait && $isunknown(scl)) status=5;
    else if (clock_wait && scl===0) status=7;
    else status=4;
  end
  scl_low=0;
  sda_low=0;
  released=status==0;
endtask

task automatic hs_prefix(input bit [2:0] master_id,output int unsigned status);
  sda_low=0; scl_low=0; wait_high();
  if(sda!==1) begin status=3; return; end
  sda_low=1; tick(); scl_low=1;
  put_checked({5'b00001,master_id},status);
  if(status==2) status=0; else if(!status) status=2;
  sda_low=0; tick(); scl_low=0; wait_high();
endtask


typedef i2c_service_types::smb_op_t smb_op_t;
localparam smb_op_t QUICK_WRITE=i2c_service_types::QUICK_WRITE;
localparam smb_op_t QUICK_READ=i2c_service_types::QUICK_READ;
localparam smb_op_t SEND_BYTE=i2c_service_types::SEND_BYTE;
localparam smb_op_t RECEIVE_BYTE=i2c_service_types::RECEIVE_BYTE;
localparam smb_op_t WRITE_BYTE=i2c_service_types::WRITE_BYTE;
localparam smb_op_t WRITE_WORD=i2c_service_types::WRITE_WORD;
localparam smb_op_t READ_BYTE=i2c_service_types::READ_BYTE;
localparam smb_op_t READ_WORD=i2c_service_types::READ_WORD;
localparam smb_op_t PROCESS_CALL=i2c_service_types::PROCESS_CALL;
localparam smb_op_t BLOCK_WRITE=i2c_service_types::BLOCK_WRITE;
localparam smb_op_t BLOCK_READ=i2c_service_types::BLOCK_READ;
localparam smb_op_t BLOCK_PROCESS_CALL=i2c_service_types::BLOCK_PROCESS_CALL;
localparam smb_op_t HOST_NOTIFY=i2c_service_types::HOST_NOTIFY;
localparam smb_op_t ALERT_RESPONSE=i2c_service_types::ALERT_RESPONSE;
localparam smb_op_t WRITE_32=i2c_service_types::WRITE_32;
localparam smb_op_t READ_32=i2c_service_types::READ_32;
localparam smb_op_t WRITE_64=i2c_service_types::WRITE_64;
localparam smb_op_t READ_64=i2c_service_types::READ_64;
function automatic byte unsigned crc8_step(input byte unsigned prev,v);
  byte unsigned b;
  b=prev^v;
  repeat(8) b=b[7]?(b<<1)^8'h07:b<<1;
  return b;
endfunction
// SMBus 3.3.1. Set to 32 on a legacy 32-byte bus.
int unsigned smb_max_block=255;
time smb_controller_bus_free_time=0;
time smb_controller_idle_high_time=50us;
time smb_controller_admission_timeout=500ms;
time smb_controller_data_low_timeout=0;
time smb_controller_data_reset_hold=35ms;
longint unsigned smb_controller_data_low_timeouts=0;
longint unsigned smb_controller_data_reset_holds=0;
longint unsigned smb_controller_data_recovery_stops=0;

bit smb_lines_high,smb_high_after_stop;
logic previous_bus_scl,previous_bus_sda;
realtime smb_high_since;
event smb_bus_observed;
always @(scl or sda or rst_n) begin
  if(rst_n!==1) begin
    smb_lines_high=0; smb_high_after_stop=0;
  end else if(scl===1 && sda===1) begin
    if(!smb_lines_high) begin
      smb_high_since=$realtime;
      smb_high_after_stop=previous_bus_scl===1 && previous_bus_sda===0;
    end
    smb_lines_high=1;
  end else begin
    smb_lines_high=0; smb_high_after_stop=0;
  end
  previous_bus_scl=scl; previous_bus_sda=sda;
  ->smb_bus_observed;
end

// A controller joining an active bus may first observe a high data bit.
task automatic smb_acquire_bus(input smb_clock_plan plan,output int unsigned status);
  realtime deadline,next_check,required_high;
  status=6;
  deadline=$realtime+plan.bus_admission_timeout;
  while(rst_n===1 && $realtime<deadline) begin
    next_check=deadline-$realtime;
    if(smb_lines_high && scl===1 && sda===1) begin
      required_high=plan.bus_idle_high_time;
      if(smb_high_after_stop && plan.bus_free_time<required_high)
        required_high=plan.bus_free_time;
      required_high-=$realtime-smb_high_since;
      if(required_high<=0) begin status=0; return; end
      if(required_high<next_check) next_check=required_high;
    end
    fork begin
      fork
        @smb_bus_observed;
        #(next_check);
      join_any
      disable fork;
    end join
    #0;
  end
  if(rst_n!==1) status=4;
endtask

task automatic smb_read_ack(input bit nack,input smb_clock_plan plan,output int unsigned status);
  logic value;
  status=0;
  start_clocked_bit(nack,value,plan);
  if(nack && value!==1) begin
    status=value===0?3:7;
    return;
  end
  finish_clocked_bit();
  if(plan!=null) plan.used=0;
endtask

// Observe SDA only after releasing our own STOP drive with SCL high.
task automatic smb_finish_stop(input smb_clock_plan plan,inout int unsigned status);
  bit data_expired;
  sda_low=0;
  scl_low=0;
  if(plan!=null) plan.owns_bus=0;
  if(plan==null || !plan.stop_data_timeout) begin tick(); return; end
  #1ps;
  data_expired=0;
  if(sda===0 && scl===1) begin
    fork begin
      fork
        wait(sda!==0 || scl!==1 || rst_n!==1);
        begin
          #(plan.stop_data_timeout);
          #0;
          data_expired=sda===0 && scl===1 && rst_n===1;
        end
      join_any
      disable fork;
    end join
  end
  if(data_expired) begin
    status=6;
    smb_controller_data_low_timeouts++;
    plan.forcing_clock_reset=1;
    scl_low=1;
    #(plan.reset_clock_hold);
    smb_controller_data_reset_holds++;
    smb_recover_stop(plan.stop_recovery_timeout,1);
  end else if(scl!==1) begin
    // Activity on SCL ended STOP qualification. Leave the lines released.
    status=3;
  end else if($isunknown(sda)) status=7;
  tick();
  plan.forcing_clock_reset=0;
endtask

task automatic smb_transfer(input smb_op_t op,input bit [6:0] target,input byte unsigned cmd,
    input byte unsigned outgoing[$],input bit use_pec,
    output byte unsigned incoming[$],output int unsigned status,
    input smb_clock_plan plan);
  byte unsigned prefix[$],crc,v;
  logic [7:0] sampled;
  bit [6:0] addr;
  bit dynamic_count,read_only;
  int n;
  int unsigned ack_status;
  status=0; incoming.delete(); addr=target; crc=0; n=0; dynamic_count=0;
  ack_status=0;
  read_only=op inside {RECEIVE_BYTE,QUICK_READ,ALERT_RESPONSE};
  if(op==ALERT_RESPONSE) addr=7'h0c;
  if(op==HOST_NOTIFY) addr=7'h08;
  if(op inside {QUICK_READ,QUICK_WRITE,HOST_NOTIFY}) use_pec=0;
  if(op inside {SEND_BYTE,WRITE_BYTE,WRITE_WORD,READ_BYTE,READ_WORD,PROCESS_CALL,
                BLOCK_WRITE,BLOCK_READ,BLOCK_PROCESS_CALL,WRITE_32,READ_32,WRITE_64,READ_64}) prefix.push_back(cmd);
  if(op==HOST_NOTIFY) prefix.push_back({target,1'b0});
  if(op inside {BLOCK_WRITE,BLOCK_PROCESS_CALL}) begin
    if(outgoing.size()>255 || outgoing.size()>smb_max_block) begin status=1; return; end
    prefix.push_back(outgoing.size());
  end
  if((op==WRITE_32 && outgoing.size()!=4) || (op==WRITE_64 && outgoing.size()!=8) ||
     (op==WRITE_BYTE && outgoing.size()!=1) ||
     (op inside {WRITE_WORD,PROCESS_CALL,HOST_NOTIFY} && outgoing.size()!=2)) begin status=1; return; end
  if(op inside {WRITE_BYTE,WRITE_WORD,WRITE_32,WRITE_64,PROCESS_CALL,HOST_NOTIFY,BLOCK_WRITE,BLOCK_PROCESS_CALL})
    foreach(outgoing[i]) prefix.push_back(outgoing[i]);
  case(op)
    RECEIVE_BYTE,READ_BYTE,ALERT_RESPONSE:n=1;
    READ_WORD,PROCESS_CALL:n=2;
    READ_32:n=4;
    READ_64:n=8;
    BLOCK_READ,BLOCK_PROCESS_CALL:dynamic_count=1;
    default:n=0;
  endcase
  sda_low=0; scl_low=0;
  if(plan!=null && plan.bus_free_time) begin
    smb_acquire_bus(plan,status);
    if(status) return;
  end else begin
    wait_high();
    if(sda!==1) begin status=3; return; end
  end
  if(plan!=null) plan.owns_bus=1;
  sda_low=1; tick(); scl_low=1;
  if(!read_only) begin
    prefix.push_front({addr,1'b0});
    foreach(prefix[i]) begin
      put_checked(prefix[i],status,0,plan); if(status) break;
      crc=crc8_step(crc,prefix[i]);
    end
    if(!status && (n || dynamic_count)) begin
      sda_low=0; tick(); release_scl(plan); wait_high();
      if(sda!==1) status=3;
      else begin sda_low=1; tick(); scl_low=1; end
    end else if(!status && use_pec) put_checked(crc,status,0,plan);
  end
  if(!status && (read_only || n || dynamic_count)) begin
    put_checked({addr,1'b1},status,op==ALERT_RESPONSE,plan);
    if(op==ALERT_RESPONSE && status==5) status=7;
    crc=crc8_step(crc,{addr,1'b1});
    if(dynamic_count && !status) begin
      for(int j=7;j>=0;j--) cycle_bit(1,v[j],plan);
      n=v; crc=crc8_step(crc,v);
      if(n>smb_max_block || (op==BLOCK_PROCESS_CALL &&
         (outgoing.size()+n>255 || outgoing.size()+n>smb_max_block))) status=1;
      // A zero count can be the last byte or can precede PEC.
      smb_read_ack(status!=0 || (!n && !use_pec),plan,ack_status);
      if(ack_status) status=ack_status;
    end
    for(int i=0;i<n+int'(use_pec) && !status;i++) begin
      for(int j=7;j>=0;j--) cycle_bit(1,sampled[j],plan);
      if($isunknown(sampled)) status=i<n?7:5;
      smb_read_ack(status!=0 || i+1==n+int'(use_pec),plan,ack_status);
      if(ack_status) status=ack_status;
      if(!status && i<n) begin incoming.push_back(sampled); crc=crc8_step(crc,sampled); end
      else if(!status && sampled!==crc) status=5;
    end
  end
  if(status!=3 && !ack_status) begin
    sda_low=1; tick(); release_scl(plan); wait_high();
    smb_finish_stop(plan,status);
    if(status inside {3,6}) incoming.delete();
  end else begin
    if(ack_status) incoming.delete();
    sda_low=0; scl_low=0; tick();
  end
  if(plan!=null) plan.owns_bus=0;
endtask

time smb_controller_clock_low_timeout=0;
time smb_controller_stop_timeout=35ms;
longint unsigned smb_controller_clock_low_timeouts=0;
longint unsigned smb_controller_recovery_stops=0;

task automatic smb_wait_clock_low_timeout(input time limit,input smb_clock_plan plan=null);
  bit expired;
  forever begin
    wait(scl===1'b0 && (plan==null || !plan.forcing_clock_reset));
    expired=0;
    fork begin
      fork
        wait(scl!==1'b0 || (plan!=null && plan.forcing_clock_reset));
        begin
          #(limit);
          #0;
          expired=scl===1'b0 && (plan==null || !plan.forcing_clock_reset);
        end
      join_any
      disable fork;
    end join
    if(expired) return;
  end
endtask

task automatic smb_recover_stop(input time limit,input bit data_recovery=0);
  bit stopped;
  stopped=0;
  fork begin
    fork
      begin
        // Establish SDA low while SCL is low, then release SCL first.
        scl_low=1; tick();
        sda_low=1; tick();
        scl_low=0; wait_high();
        sda_low=0; tick();
        stopped=scl===1'b1 && sda===1'b1;
      end
      #(limit);
      wait(rst_n!==1);
    join_any
    disable fork;
  end join
  sda_low=0; scl_low=0;
  if(stopped && rst_n===1) begin
    if(data_recovery) smb_controller_data_recovery_stops++;
    else smb_controller_recovery_stops++;
  end
endtask

task automatic smbus(input smb_op_t op,input bit [6:0] target,input byte unsigned cmd,
    input byte unsigned outgoing[$],input bit use_pec,
    output byte unsigned incoming[$],output int unsigned status);
  smb_clock_plan plan;
  time clock_limit,stop_limit,data_limit,reset_hold,bus_free,idle_high,admission_limit;
  bit expired;
  if(smb_suspend_aware && smbsus_n!==1'b1) begin
    incoming.delete(); status=i2c_service_types::SMB_STATUS_SUSPENDED;
    return;
  end
  if(rst_n!==1) begin incoming.delete(); status=4; return; end
  clock_limit=smb_controller_clock_low_timeout;
  stop_limit=smb_controller_stop_timeout;
  data_limit=smb_controller_data_low_timeout;
  reset_hold=smb_controller_data_reset_hold;
  bus_free=smb_controller_bus_free_time;
  idle_high=smb_controller_idle_high_time;
  admission_limit=smb_controller_admission_timeout;
  if(clock_limit && !stop_limit)
    $fatal(1,"SMBus clock-low detection requires a positive STOP recovery budget");
  if($isunknown({clock_limit,stop_limit,data_limit,reset_hold,bus_free,idle_high,admission_limit}) ||
     (data_limit && (!stop_limit || !reset_hold)) || (bus_free && (!idle_high || !admission_limit))) begin
    incoming.delete(); status=1; return;
  end
  if(clock_limit || data_limit || bus_free || smb_controller_extra_low.size()) begin
    plan=new();
    plan.extra_low=smb_controller_extra_low;
    plan.limit=smb_controller_stretch_limit;
    plan.stop_data_timeout=data_limit;
    plan.reset_clock_hold=reset_hold;
    plan.stop_recovery_timeout=stop_limit;
    plan.bus_free_time=bus_free;
    plan.bus_idle_high_time=idle_high;
    plan.bus_admission_timeout=admission_limit;
  end
  if(!clock_limit && !data_limit && !bus_free) begin
    smb_transfer(op,target,cmd,outgoing,use_pec,incoming,status,plan);
    return;
  end
  expired=0;
  fork begin
    fork
      smb_transfer(op,target,cmd,outgoing,use_pec,incoming,status,plan);
      if(clock_limit) begin
        smb_wait_clock_low_timeout(clock_limit,plan);
        expired=1;
      end else wait(1'b0);
      wait(rst_n!==1);
    join_any
    disable fork;
  end join
  if(expired) begin
    smb_controller_extending=0;
    smb_controller_clock_low_timeouts++;
    incoming.delete(); status=6;
    if(plan.owns_bus && rst_n===1) smb_recover_stop(stop_limit);
    sda_low=0; scl_low=0;
  end
  if(rst_n!==1) begin
    smb_controller_extending=0;
    sda_low=0; scl_low=0; incoming.delete(); status=4;
  end
endtask

// Isolate disable fork from independent bus workers.
task automatic smb_deadline(input smb_op_t op,input bit [6:0] target,
    input byte unsigned cmd,input byte unsigned payload[$],input bit pec,
    input time budget,output byte unsigned result[$],output int unsigned status);
  bit done;
  result.delete(); status=6;
  if(!budget) return;
  fork begin
    fork
      begin smbus(op,target,cmd,payload,pec,result,status); done=1; end
      #(budget);
    join_any
    disable fork;
  end join
  if(!done) begin
    smb_controller_extending=0;
    sda_low=0; scl_low=0; result.delete(); status=6;
  end
endtask

// Notify uses Host Notify framing with a zero data word and no PEC.
task automatic notify_arp_controller(input logic [6:0] source,input time budget,
                                     output int unsigned status);
  byte unsigned payload[$],ignored[$];
  status=1;
  if(rst_n!==1) begin status=4; return; end
  if($isunknown({source,budget}) || !budget || !(source inside {[7'h08:7'h77]})) return;
  payload='{8'h00,8'h00};
  smb_deadline(HOST_NOTIFY,source,8'h00,payload,0,budget,ignored,status);
endtask

// Complete one ARA at a time and retain only replies that pass its checks.
task automatic smb_alert_drain(input bit use_alert_pin,input bit use_pec,
    input int unsigned max_responses,input time budget,
    output i2c_service_types::smb_alert_reply_t records[$],output int unsigned status);
  byte unsigned incoming[$];
  i2c_service_types::smb_alert_reply_t record_data;
  bit finished;
  records.delete(); status=1; finished=0;
  if(rst_n!==1) begin status=4; return; end
  if(!max_responses || !budget || $isunknown(budget)) return;

  fork begin
    fork
      begin
        forever begin
          status=0;
          if(use_alert_pin && smbalert_n!==1'b0) begin
            if(smbalert_n!==1'b1) status=8;
            break;
          end
          if(records.size()>=max_responses) begin status=9; break; end
          smbus(ALERT_RESPONSE,7'h0c,0,{},use_pec,incoming,status);
          if(status==2 && !incoming.size()) begin
            if(!use_alert_pin || smbalert_n===1'b1) status=0;
            else if(smbalert_n!==1'b0) status=8;
            break;
          end
          if(status) break;
          if(incoming.size()!=1 || $isunknown(incoming[0])) begin status=7; break; end
          record_data='{address:incoming[0][7:1],low_bit:incoming[0][0]};
          records.push_back(record_data);
        end
        finished=1;
      end
      #(budget);
      wait(rst_n!==1);
    join_any
    disable fork;
  end join
  if(!finished || rst_n!==1) begin
    smb_controller_extending=0;
    scl_low=0; sda_low=0;
    status=rst_n===1?6:4;
  end
endtask

typedef struct {smb_op_t op; byte unsigned cmd; bit pec;} command_t;
command_t manufacturer[string];
task automatic named_command(input string key,input bit [6:0] addr,
    input byte unsigned payload[$],input time budget,
    output byte unsigned result[$],output int unsigned status);
  command_t c;
  if(!manufacturer.exists(key)) begin status=7; result.delete(); return; end
  c=manufacturer[key];
  smb_deadline(c.op,addr,c.cmd,payload,c.pec,budget,result,status);
endtask

// The journal lives on the controller, outside a cancellable UVM command.
bit [127:0] arp_pending[bit [6:0]];

// Pool is supplied in preference order and contains only unused addresses.
task automatic arp_discover(input bit [6:0] pool[$],input time budget,
    output bit [127:0] devices[bit [6:0]],output int unsigned status);
  byte unsigned send_q[$],recv_q[$];
  bit [127:0] udid;
  bit used[bit [6:0]];
  bit seen[bit [127:0]];
  int next_slot;
  devices.delete();
  foreach(pool[i]) begin
    if(pool[i]<8 || pool[i]>=120 || pool[i] inside {8,12,7'h61} || used.exists(pool[i])) begin
      status=1; return;
    end
    if(arp_pending.exists(pool[i])) begin status=10; return; end
    used[pool[i]]=1;
  end
  smb_deadline(SEND_BYTE,'h61,1,send_q,1,budget,recv_q,status);
  if(status) return;
  next_slot=0;
  forever begin
    bit [6:0] chosen;
    send_q.delete();
    smb_deadline(BLOCK_READ,'h61,3,send_q,1,budget,recv_q,status);
    if(status==2) begin status=0; return; end
    if(status) return;
    if(recv_q.size()!=17 || !recv_q[16][0]) begin status=1; return; end
    for(int j=0;j<16;j++) udid[127-8*j-:8]=recv_q[j];
    if(seen.exists(udid)) begin status=9; return; end
    seen[udid]=1;
    if(recv_q[16]!=8'hff && udid[127:126]==0) begin
      chosen=recv_q[16][7:1];
      if(!(chosen inside {[7'h09:7'h77]}) || chosen inside {7'h0c,7'h61} ||
         devices.exists(chosen) || arp_pending.exists(chosen)) begin status=10; return; end
    end else begin
      while(next_slot<pool.size() && devices.exists(pool[next_slot])) next_slot++;
      if(next_slot>=pool.size()) begin status=8; return; end
      chosen=pool[next_slot++];
    end
    send_q=recv_q; send_q[16]={chosen,1'b1};
    smb_deadline(BLOCK_WRITE,'h61,4,send_q,1,budget,recv_q,status);
    if(status) return;
    devices[chosen]=udid;
  end
endtask


// Only probe addresses explicitly declared safe for Quick Write by the harness.
task automatic arp_allocate(input bit[6:0] candidates[$],input time budget,
    output bit [127:0] devices[bit[6:0]],output int unsigned status);
  bit [6:0] free_pool[$];
  bit seen[bit[6:0]];
  byte unsigned empty[$],response[$];
  status=1; devices.delete();
  foreach(candidates[i]) begin
    bit[6:0] a;
    a=candidates[i];
    if(a<8 || a>=120 || a inside {8,12,7'h61} || seen.exists(a)) continue;
    if(arp_pending.exists(a)) continue;
    seen[a]=1;
    smb_deadline(QUICK_WRITE,a,0,empty,0,budget,response,status);
    if(status==2) free_pool.push_back(a);
    else if(status) return;
  end
  arp_discover(free_pool,budget,devices,status);
endtask


// No transactions to candidate addresses. The owner supplies an authoritative
// inventory. Persistent leases prevent reuse after partial ARP discovery.
bit [127:0] leased[bit[6:0]];
task automatic arp_inventory(input bit[127:0] allowed,occupied,
    input time budget,output bit[127:0] assigned[bit[6:0]],output int unsigned status);

  bit [127:0] empty[bit [6:0]],missing;
  inventory_pass(allowed,occupied,budget,0,empty,assigned,missing,status);
endtask

task automatic arp_managed(input bit [127:0] allowed,occupied,input time budget,
    input bit [127:0] reservations[bit [6:0]],
    output bit [127:0] assigned[bit [6:0]],pending[bit [6:0]],
    output bit [127:0] missing,output int unsigned status);
  inventory_pass(allowed,occupied,budget,1,reservations,assigned,missing,status);
  pending=arp_pending;
endtask

// Call only after independent confirmation of removal. A stale request
// cannot remove a lease subsequently acquired by a different target.
task automatic arp_release(input bit [6:0] addr,input bit [127:0] expected_uid,
    output int unsigned status);
  status=10;
  if(!leased.exists(addr) && !arp_pending.exists(addr)) return;
  if(leased.exists(addr) && leased[addr]!=expected_uid) return;
  if(arp_pending.exists(addr) && arp_pending[addr]!=expected_uid) return;
  leased.delete(addr); arp_pending.delete(addr);
  status=0;
endtask

task automatic inventory_pass(input bit [127:0] allowed,occupied,input time budget,
    input bit managed,input bit [127:0] reservations[bit [6:0]],
    output bit [127:0] assigned[bit [6:0]],output bit [127:0] missing,
    output int unsigned status);
  byte unsigned tx[$],rx[$];
  bit [127:0] uid,available;
  bit [6:0] chosen,reported;
  bit seen[bit[127:0]];
  bit [6:0] pinned[bit[127:0]];
  bit [127:0] confirmed;
  assigned.delete(); missing='0; status=1;
  available=allowed & ~occupied;
  for(int i=0;i<128;i++)
    if(i<9 || i>=120 || i inside {12,7'h61}) available[i]=0;
  if(managed) begin
    if(!budget) return;
    foreach(reservations[a]) begin
      if(!available[a] || pinned.exists(reservations[a])) return;
      if((leased.exists(a) && leased[a]!=reservations[a]) ||
         (arp_pending.exists(a) && arp_pending[a]!=reservations[a])) begin
        status=10; return;
      end
      pinned[reservations[a]]=a;
      missing[a]=1;
      available[a]=0;
    end
  end
  foreach(arp_pending[a]) available[a]=0;
  smb_deadline(SEND_BYTE,'h61,1,tx,1,budget,rx,status);
  if(status) return;
  forever begin
    bit fixed_target;
    tx.delete();
    smb_deadline(BLOCK_READ,'h61,3,tx,1,budget,rx,status);
    if(status==2) begin status=0; return; end
    if(status) return;
    if(rx.size()!=17 || !rx[16][0]) begin status=1; return; end
    for(int j=0;j<16;j++) uid[127-8*j-:8]=rx[j];
    if(seen.exists(uid)) begin status=9; return; end
    seen[uid]=1;
    reported=rx[16][7:1]; chosen=0;
    fixed_target=rx[16]!=8'hff && uid[127:126]==0;
    if(fixed_target &&
       (!(reported inside {[7'h09:7'h77]}) || reported inside {7'h0c,7'h61} ||
        !allowed[reported] || occupied[reported] || assigned.exists(reported) ||
        (pinned.exists(uid) && pinned[uid]!=reported) ||
        (reservations.exists(reported) && reservations[reported]!=uid) ||
        (leased.exists(reported) && leased[reported]!=uid) ||
        (arp_pending.exists(reported) && arp_pending[reported]!=uid))) begin
      status=10;
      return;
    end
    // Retry an interrupted assignment at its original destination.
    foreach(arp_pending[a]) if(arp_pending[a]==uid) begin
      if(!managed || !allowed[a] || occupied[a] ||
         (fixed_target && a!=reported) ||
         (pinned.exists(uid) && pinned[uid]!=a)) begin status=10; return; end
      chosen=a; break;
    end
    if(!chosen && fixed_target) chosen=reported;
    if(!chosen && pinned.exists(uid)) chosen=pinned[uid];
    if(!chosen) foreach(leased[a])
      if(leased[a]==uid && available[a]) begin chosen=a; break; end
    if(!chosen && available[reported] && !leased.exists(reported)) chosen=reported;
    if(!chosen) for(int i=9;i<120;i++)
      if(available[i] && !leased.exists(i[6:0])) begin chosen=i[6:0]; break; end
    if(!chosen) begin status=8; return; end
    tx=rx; tx[16]={chosen,1'b1};
    // A timeout or driver cancellation can occur after the target
    // accepts its new address. Protect both old and new slots until known.
    if(managed) arp_pending[chosen]=uid;
    smb_deadline(BLOCK_WRITE,'h61,4,tx,1,budget,rx,status);
    if(status) return;
    if(managed) begin
      arp_directed(chosen,0,budget,confirmed,status);
      if(status) return;
      if(confirmed!=uid) begin status=11; return; end
      arp_pending.delete(chosen);
      missing[chosen]=0;
    end
    for(int i=9;i<120;i++)
      if(leased.exists(i[6:0]) && leased[i[6:0]]==uid) leased.delete(i[6:0]);
    leased[chosen]=uid; assigned[chosen]=uid; available[chosen]=0;
  end
endtask

task automatic arp_directed(input bit [6:0] dest,input bit reset_device,
    input time budget,output bit [127:0] uid,output int unsigned status);
  byte unsigned tx[$],rx[$];
  uid=0; status=1;
  if(dest<9 || dest>=120 || dest inside {12,7'h61}) return;
  smb_deadline(reset_device?SEND_BYTE:BLOCK_READ,7'h61,{dest,!reset_device},
               tx,1,budget,rx,status);
  if(status || reset_device) return;
  if(rx.size()!=17 || rx[16]!={dest,1'b1}) begin status=1; return; end
  for(int i=0;i<16;i++) uid[127-8*i-:8]=rx[i];
endtask

// Enumerators acknowledge an existing address and leave allocation to the ARP Controller.
task automatic arp_enumerate(input time budget,
    output bit [127:0] devices[bit [6:0]],output logic [127:0] stopped_uid,
    output logic [6:0] stopped_address,output int unsigned status);
  byte unsigned tx[$],rx[$];
  bit seen[bit [127:0]];
  bit [127:0] uid,confirmed;
  bit [6:0] reported;
  devices.delete();
  stopped_uid='x; stopped_address='x; status=1;
  if(!budget || $isunknown(budget)) return;
  if(rst_n!==1) begin status=4; return; end
  smb_deadline(SEND_BYTE,7'h61,8'h01,tx,1,budget,rx,status);
  if(status) return;
  forever begin
    tx.delete();
    smb_deadline(BLOCK_READ,7'h61,8'h03,tx,1,budget,rx,status);
    if(status==2) begin status=0; return; end
    if(status) return;
    if(rx.size()!=17 || !rx[16][0]) begin status=1; return; end
    for(int i=0;i<16;i++) uid[127-8*i-:8]=rx[i];
    stopped_uid=uid;
    if(rx[16]==8'hff) begin status=12; return; end
    reported=rx[16][7:1]; stopped_address=reported;
    if(seen.exists(uid)) begin status=9; return; end
    if(!(reported inside {[7'h09:7'h77]}) || reported inside {7'h0c,7'h61}) begin
      status=1;
      return;
    end
    if(devices.exists(reported) || (leased.exists(reported) && leased[reported]!=uid) ||
       arp_pending.exists(reported)) begin status=10; return; end

    tx=rx;
    smb_deadline(BLOCK_WRITE,7'h61,8'h04,tx,1,budget,rx,status);
    if(status) return;
    arp_directed(reported,0,budget,confirmed,status);
    if(status) return;
    if(confirmed!=uid) begin status=11; return; end
    devices[reported]=uid;
    seen[uid]=1;
    stopped_uid='x; stopped_address='x;
  end
endtask


// Enter and leave with SCL low. Do not drive a falling edge after losing
// arbitration on the receiver's final NACK.
task automatic segment_read(input bit final_byte,output logic [7:0] value,
                            output int unsigned code);
  logic ack;
  code=0;
  for(int j=7;j>=0;j--) begin
    cycle_bit(1,value[j]);
    if($isunknown(value[j])) begin code=5; return; end
  end
  start_clocked_bit(final_byte,ack);
  if(final_byte && ack!==1) begin code=ack===0?3:5; return; end
  finish_clocked_bit(1); sda_low=0;
endtask

// Track observed START/STOP edges even between active service calls.
bit combined_busy=0;
always @(sda or negedge rst_n) begin
  if(rst_n!==1) combined_busy=0;
  else if(scl===1 && !$isunknown(sda)) combined_busy=!sda;
end

task automatic segment_start(output int unsigned code);
  code=0; sda_low=0; tick(); scl_low=0; wait_high();
  if(sda!==1) begin code=sda===0?3:5; return; end
  sda_low=1; hs_rise_assist_armed=0; tick(); scl_low=1; tick();
endtask

// A reserved preamble must leave the ninth bit recessive.
task automatic put_released_prefix(input bit [7:0] value,output int unsigned code);
  put_checked(value,code,1);
  if(code==2) code=0;
  else if(!code) code=8;
endtask

task automatic combined_attempt(input int unsigned addresses[$],input bit ten[$],reads[$],
    input int unsigned lengths[$],input logic [7:0] outgoing[$],
    input int unsigned budget,output logic [7:0] incoming[$],
    output int unsigned counts[$],completed,status,
    input int unsigned extra_idle,output int unsigned elapsed,output bit data_phase,accepted_address,
    input bit use_pec=0,input int hs_master=-1,
    input int unsigned prefix_ticks=1,hs_ticks=1,input bit start_byte=0);
  longint unsigned needed;
  int unsigned pos,rc;
  int selected;
  bit done,hs;
  byte unsigned crc;
  elapsed=0; data_phase=0; accepted_address=0;
  incoming.delete(); counts.delete(); completed=0; status=1;
  if(!budget || !addresses.size() || addresses.size()!=ten.size() ||
     addresses.size()!=reads.size() || addresses.size()!=lengths.size()) return;
  if($isunknown(hs_master) || hs_master< -1 || hs_master>7) return;
  hs=hs_master>=0;
  if((hs || start_byte) && ($isunknown(prefix_ticks) || !prefix_ticks)) return;
  if(hs && (use_pec || $isunknown(hs_ticks) || !hs_ticks || prefix_ticks<hs_ticks)) return;
  needed=0; crc=0;
  foreach(addresses[i]) begin
    if(addresses[i]>(ten[i]?1023:127) || (reads[i] && !lengths[i])) return;
    if(use_pec && (ten[i] || $isunknown(addresses[i]) ||
       addresses[i]!=addresses[0] || !lengths[i])) return;
    if(!reads[i]) needed+=lengths[i];
  end
  if(needed!=outgoing.size()) return;
  foreach(outgoing[j]) if($isunknown(outgoing[j])) return;
  repeat(addresses.size()) counts.push_back(0);
  pos=0; selected=-1; rc=0;
  fork begin
    fork
      begin
        idle();
        if(hs || start_byte) phase_ticks=prefix_ticks;
        // A high data bit within another transaction is not bus idle.
        // Observe a free interval on consecutive reference edges.
        begin
          longint unsigned free_samples;
          free_samples=0;
          while(free_samples<64'd2+extra_idle) begin
            tick();
            if(!combined_busy && scl===1 && sda===1) free_samples++;
            else free_samples=0;
          end
        end
        if(hs || start_byte) begin
          sda_low=1; tick(); scl_low=1; tick();
          if(start_byte) begin
            put_released_prefix(8'h01,rc);
            if(!rc && hs) segment_start(rc);
          end
          if(!rc && hs) put_released_prefix({5'b00001,hs_master[2:0]},rc);
          if(!rc) begin phase_ticks=hs?hs_ticks:1; hs_payload_clock=hs; end
        end
        foreach(addresses[i]) begin
          int unsigned addr;
          if(rc) break;
          addr=addresses[i]; data_phase=0;
          if(!i && !hs && !start_byte) begin
            sda_low=1; tick(); scl_low=1; tick();
          end else segment_start(rc);
          if(rc) break;
          if(ten[i]) begin
            if(!reads[i] || selected!=int'(addr)) begin
              put_checked({5'b11110,addr[9:8],1'b0},rc,1);
              if(!rc) put_checked(addr[7:0],rc,1);
              if(!rc) accepted_address=1;
              if(!rc && reads[i]) segment_start(rc);
            end
            if(!rc && reads[i]) put_checked({5'b11110,addr[9:8],1'b1},rc,1);
            selected=addr;
          end else begin
            selected=-1;
            put_checked({addr[6:0],reads[i]},rc,1);
            if(use_pec && !rc) crc=crc8_step(crc,{addr[6:0],reads[i]});
          end
          if(rc) break;
          accepted_address=1; data_phase=1;
          repeat(lengths[i]) begin
            if(reads[i]) begin
              logic [7:0] value;
              segment_read(counts[i]+1==lengths[i] &&
                           !(use_pec && i+1==addresses.size()),value,rc);
              if(!rc) begin
                incoming.push_back(value);
                if(use_pec) crc=crc8_step(crc,value);
              end
            end else begin
              put_checked(outgoing[pos],rc,1);
              if(use_pec && !rc) crc=crc8_step(crc,outgoing[pos]);
              pos++;
            end
            if(rc) break;
            counts[i]++;
          end
          if(rc) break;
          if(use_pec && i+1==addresses.size()) begin
            if(reads[i]) begin
              logic [7:0] received_pec;
              segment_read(1,received_pec,rc);
              if(!rc && received_pec!==crc) rc=7;
            end else put_checked(crc,rc,1);
            if(rc) break;
          end
          completed++;
        end
        if(rc inside {0,2,7,8}) begin
          sda_low=1; tick(); scl_low=0; wait_high();
          sda_low=0; hs_payload_clock=0; tick();
          if(sda!==1) rc=5;
        end
        done=1;
      end
      repeat(budget) begin sample_edge(); elapsed++; end
      wait(rst_n!==1);
    join_any
    disable fork;
  end join
  idle();
  status=rst_n!==1?6:done?rc:4;
endtask

task automatic combined_transfer(input int unsigned addresses[$],input bit ten[$],reads[$],
    input int unsigned lengths[$],input logic [7:0] outgoing[$],
    input int unsigned budget,output logic [7:0] incoming[$],
    output int unsigned counts[$],completed,status,input bit use_pec=0,
    input int hs_master=-1,input int unsigned prefix_ticks=1,hs_ticks=1,input bit start_byte=0);
  int unsigned elapsed;
  bit data_phase,accepted_address;
  combined_attempt(addresses,ten,reads,lengths,outgoing,budget,incoming,
                   counts,completed,status,0,elapsed,data_phase,accepted_address,use_pec,
                   hs_master,prefix_ticks,hs_ticks,start_byte);
endtask

// Device ID selects one participating target within a repeated-START chain.
task automatic read_device_id(input bit [6:0] target,input int unsigned budget,
    output logic [23:0] identification,output int unsigned status,
    input int hs_master=-1,input int unsigned prefix_ticks=1,hs_ticks=1,input bit start_byte=0);
  logic [7:0] incoming[$];
  int unsigned counts[$],completed;
  identification='x; status=1;
  if(!(target inside {[8:119]})) return;
  combined_transfer('{124,124},'{0,0},'{0,1},'{1,3},'{{target,1'b0}},
                    budget,incoming,counts,completed,status,0,hs_master,prefix_ticks,hs_ticks,start_byte);
  if(!status && incoming.size()==3)
    identification={incoming[0],incoming[1],incoming[2]};
  else if(!status) status=5;
endtask

// General Call uses the bus-level ACK observed from all participating targets.
task automatic general_call(input logic [7:0] command,input logic [7:0] payload[$],
    input int unsigned budget,output int unsigned acknowledged,status,
    input int hs_master=-1,input int unsigned prefix_ticks=1,hs_ticks=1,input bit start_byte=0);
  logic [7:0] outgoing[$],incoming[$];
  int unsigned counts[$],completed;
  acknowledged=0; status=1;
  if($isunknown(command)) return;
  if(command[0]) begin
    if(!(command[7:1] inside {[8:119]})) return;
  end else if(!(command inside {8'h04,8'h06}) || payload.size()) return;
  outgoing=payload; outgoing.push_front(command);
  combined_transfer('{0},'{0},'{0},'{outgoing.size()},outgoing,budget,
                    incoming,counts,completed,status,0,hs_master,prefix_ticks,hs_ticks,start_byte);
  if(counts.size()) acknowledged=counts[0];
endtask

// Each backoff entry permits one additional attempt. The common
// deadline includes waiting for the winning transaction to finish.
task automatic retry_combined(input int unsigned addresses[$],input bit ten[$],reads[$],
    input int unsigned lengths[$],input logic [7:0] outgoing[$],
    input int unsigned budget,backoff[$],input bit retry_address_nack,allow_replay,
    output logic [7:0] incoming[$],output int unsigned counts[$],completed,
    output int unsigned results[$],segments[$],elapsed_ticks[$],output int unsigned status,
    input int hs_master=-1,input int unsigned prefix_ticks=1,hs_ticks=1,input bit use_pec=0,input bit start_byte=0);
  int unsigned remaining,elapsed,extra;
  bit data_phase,accepted_address;
  results.delete(); segments.delete(); elapsed_ticks.delete();
  counts.delete(); incoming.delete(); status=1; completed=0;
  remaining=budget; extra=0;
  forever begin
    combined_attempt(addresses,ten,reads,lengths,outgoing,remaining,incoming,
                     counts,completed,status,extra,elapsed,data_phase,accepted_address,use_pec,
                     hs_master,prefix_ticks,hs_ticks,start_byte);
    if(status==1) return;
    results.push_back(status); segments.push_back(completed);
    elapsed_ticks.push_back(elapsed);
    if(results.size()>backoff.size()) return;
    if(status!=3 && !(status==2 && retry_address_nack && !data_phase)) return;
    if(accepted_address && !allow_replay) return;
    if(elapsed>=remaining) begin status=4; return; end
    remaining-=elapsed;
    extra=backoff[results.size()-1];
  end
endtask


// Reconcile a timed-out assignment without Prepare, Assign or Reset.
task automatic arp_reconcile(input bit [6:0] addr,input time budget,
    output bit [127:0] observed,output int unsigned status);
  bit [127:0] expected_uid;
  observed=0; status=1;
  if(!budget) return;
  status=10;
  if(!arp_pending.exists(addr)) return;
  expected_uid=arp_pending[addr];
  arp_directed(addr,0,budget,observed,status);
  if(status) return;
  if(observed!=expected_uid) begin status=11; return; end
  if(!arp_pending.exists(addr) || arp_pending[addr]!=expected_uid ||
     (leased.exists(addr) && leased[addr]!=observed)) begin status=10; return; end
  for(int i=9;i<120;i++)
    if(leased.exists(i[6:0]) && leased[i[6:0]]==observed) leased.delete(i[6:0]);
  leased[addr]=observed;
  arp_pending.delete(addr);
endtask

// Combined reads and page-safe writes. One deadline covers all STOPs
// and address-only polls. Never replay a payload after a failed transfer.
task automatic pointer_transfer(input int unsigned target,input bit ten_bit,rd,
    input longint unsigned offset,input int unsigned pointer_bytes,input bit lsb_first,
    input longint unsigned capacity,input int unsigned page_bytes,length,
    input logic [7:0] payload[$],input int unsigned budget,poll_limit,poll_gap,
    output logic [7:0] incoming[$],output int unsigned chunks[$],polls[$],
    output int unsigned completed,elapsed_ticks,status,
    input int hs_master=-1,input int unsigned prefix_ticks=1,hs_ticks=1,
    input bit poll_high_speed=1,input bit start_byte=0);
  int unsigned remaining;
  status=1; completed=0; elapsed_ticks=0;
  incoming.delete(); chunks.delete(); polls.delete();
  if(!budget || !length || pointer_bytes<1 || pointer_bytes>4 ||
     target>(ten_bit?1023:127) || !capacity ||
     capacity>(64'd1<<(8*pointer_bytes)) || offset>=capacity ||
     length>capacity-offset || length>32'h7ffffffb ||
     (rd?payload.size()!=0:payload.size()!=length)) return;
  if(page_bytes && page_bytes>capacity) return;
  foreach(payload[i]) if($isunknown(payload[i])) return;
  remaining=budget;
  while(completed<length) begin
    longint unsigned addr;
    int unsigned n,used,segments,counts[$],addresses[$],sizes[$];
    logic [7:0] bytes[$],received[$];
    bit ten[$],reads[$],data_phase,accepted;
    if(!remaining) begin status=4; return; end
    addr=offset+completed; n=length-completed;
    if(!rd && page_bytes) begin
      int unsigned room;
      room=page_bytes-addr%page_bytes;
      if(n>room) n=room;
    end
    for(int j=0;j<pointer_bytes;j++)
      bytes.push_back(addr>>(8*(lsb_first?j:pointer_bytes-1-j)));
    if(!rd) for(int j=0;j<n;j++) bytes.push_back(payload[completed+j]);
    addresses.push_back(target); sizes.push_back(bytes.size());
    ten.push_back(ten_bit); reads.push_back(0);
    if(rd) begin
      addresses.push_back(target); sizes.push_back(n);
      ten.push_back(ten_bit); reads.push_back(1);
    end
    combined_attempt(addresses,ten,reads,sizes,bytes,remaining,received,
                     counts,segments,status,0,used,data_phase,accepted,0,
                     hs_master,prefix_ticks,hs_ticks,start_byte);
    elapsed_ticks+=used; remaining-=used;
    if(rd) incoming=received;
    if(status) return;
    chunks.push_back(n); polls.push_back(0); completed+=n;
    if(rd || !poll_limit) continue;
    repeat(poll_limit) begin
      if(!remaining) begin status=4; return; end
      polls[$]++;
      combined_attempt('{target},'{ten_bit},'{0},'{0},{},remaining,received,
                       counts,segments,status,poll_gap,used,data_phase,accepted,0,
                       poll_high_speed?hs_master:-1,prefix_ticks,hs_ticks,start_byte);
      elapsed_ticks+=used; remaining-=used;
      if(!status) break;
      if(status!=2 || data_phase) return;
    end
    if(status) begin status=7; return; end
  end
endtask
