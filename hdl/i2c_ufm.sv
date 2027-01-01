// SPDX-License-Identifier: Apache-2.0
package i2c_ufm_pkg;
  timeunit 1ns; timeprecision 1ps;

  typedef enum {UFM_DONE,UFM_INVALID,UFM_BUSY,UFM_RESET} status_t;
  typedef enum int {
    UFM_LOW_TIME, UFM_HIGH_TIME, UFM_PERIOD, UFM_DATA_SETUP,
    UFM_DATA_HOLD, UFM_START_HOLD, UFM_RESTART_SETUP, UFM_STOP_SETUP, UFM_BUS_FREE
  } timing_fault_t;
  typedef struct packed {
    time low_time,high_time,data_hold,start_hold,start_setup,stop_setup,bus_free;
  } timing_t;
  localparam timing_t DEFAULT_TIMING='{100ns,100ns,10ns,50ns,50ns,50ns,80ns};

  function automatic bit valid_timing(input timing_t t);
    return !$isunknown(t) && t.low_time>=50ns && t.high_time>=50ns &&
           real'(t.low_time)+real'(t.high_time)>=200.0 &&
           t.data_hold>=10ns && t.low_time>=t.data_hold &&
           t.low_time-t.data_hold>=30ns &&
           t.start_hold>=50ns && t.start_setup>=50ns && t.stop_setup>=50ns && t.bus_free>=80ns;
  endfunction

  class segment;
    realtime started,finished;
    logic [7:0] header;
    logic [9:0] address;
    bit ten_bit,start_byte,after_start_byte,general_call,restarted,repeated_end;
    bit malformed,aborted,overflow,software_reset,address_programmed;
    bit [8:0] timing_faults;
    logic ninth[$];
    logic [7:0] data[$];
  endclass
endpackage

interface i2c_ufm_controller_if(input logic rst_n,output logic uscl,usda);
  timeunit 1ns; timeprecision 1ps;
  import i2c_ufm_pkg::*;
  bit busy;

  initial begin uscl=1; usda=1; end

  task automatic start_condition(input bit restart,input timing_t t);
    if(restart) begin
      #(t.data_hold); usda=1;
      #(t.low_time-t.data_hold); uscl=1;
      #(t.start_setup);
    end
    usda=0; #(t.start_hold); uscl=0;
  endtask

  task automatic send_bit(input bit value,input timing_t t);
    #(t.data_hold); usda=value;
    #(t.low_time-t.data_hold); uscl=1;
    #(t.high_time); uscl=0;
  endtask

  task automatic send_byte(input bit [7:0] value,input timing_t t);
    for(int i=7;i>=0;i--) send_bit(value[i],t);
    send_bit(1,t);
  endtask

  task automatic stop_condition(input timing_t t);
    #(t.data_hold); usda=0;
    #(t.low_time-t.data_hold); uscl=1;
    #(t.stop_setup); usda=1;
    #(t.bus_free);
  endtask

  task automatic write_chain(input int unsigned addresses[$],input bit ten[$],
      input int unsigned lengths[$],input logic [7:0] payload[$],
      output int unsigned completed,output status_t status,
      input bit start_byte=0,input timing_t t=DEFAULT_TIMING);
    longint unsigned total;
    int unsigned next_byte;
    bit done;
    completed=0; status=UFM_INVALID;
    if(busy) begin status=UFM_BUSY; return; end
    if(rst_n!==1) begin status=UFM_RESET; return; end
    if(!valid_timing(t) || !addresses.size() ||
       addresses.size()!=ten.size() || addresses.size()!=lengths.size()) return;
    total=0;
    foreach(addresses[i]) begin
      if($isunknown({addresses[i],lengths[i]})) return;
      if(ten[i]) begin
        if(addresses[i]>1023) return;
      end else if(addresses[i]==0) begin
        if(lengths[i]!=1 || total>=payload.size() ||
           !(payload[total] inside {8'h04,8'h06})) return;
      end else if(!(addresses[i] inside {[8:119]})) return;
      total+=lengths[i];
    end
    if(total!=payload.size()) return;
    foreach(payload[i]) if($isunknown(payload[i])) return;

    busy=1; next_byte=0; done=0;
    fork begin
      fork
        begin
          #(t.bus_free);
          if(start_byte) begin
            start_condition(0,t);
            send_byte(8'h01,t);
          end
          foreach(addresses[i]) begin
            start_condition(start_byte || i!=0,t);
            if(ten[i]) begin
              send_byte({5'b11110,addresses[i][9:8],1'b0},t);
              send_byte(addresses[i][7:0],t);
            end else send_byte({addresses[i][6:0],1'b0},t);
            repeat(lengths[i]) send_byte(payload[next_byte++],t);
            completed++;
          end
          stop_condition(t);
          done=1;
        end
        wait(rst_n!==1);
      join_any
      disable fork;
    end join
    uscl=1; usda=1; busy=0;
    status=done && rst_n===1?UFM_DONE:UFM_RESET;
  endtask
endinterface

interface i2c_ufm_rx_if(input logic rst_n,uscl,usda);
  timeunit 1ns; timeprecision 1ps;
  import i2c_ufm_pkg::*;

  mailbox #(segment) observed=new(),received=new();
  bit target_enabled,target_ten,general_reset,general_program;
  bit check_timing;
  bit [9:0] address=10'h20,reset_address=10'h20;
  bit strap_valid;
  bit [9:0] strap_address;
  int unsigned max_payload=4096;
  int unsigned software_resets,address_programs;

  function automatic bit configure_target(input int unsigned target_address,input bit ten=0,
      input bit reset_enable=0,program_enable=0,input int hardware_address=-1);
    if($isunknown({target_address,hardware_address}) ||
       (ten?target_address>1023:!(target_address inside {[8:119]}))) return 0;
    if(hardware_address!=-1 &&
       (ten?!(hardware_address inside {[0:1023]}):!(hardware_address inside {[8:119]}))) return 0;
    target_enabled=1; target_ten=ten;
    address=target_address; reset_address=target_address;
    general_reset=reset_enable; general_program=program_enable;
    strap_valid=hardware_address!=-1; strap_address=hardware_address[9:0];
    return 1;
  endfunction

  segment frame;
  logic last_clock=1,last_data=1,sampled_data;
  logic [7:0] shift;
  int unsigned bit_count,byte_count;
  bit pending_bit,preamble_seen;
  bit saw_stop,saw_fall,saw_data_rise;
  realtime last_stop_at,fall_at,rise_at,data_change_at,prior_data_rise_at,data_setup_at_rise;

  function automatic void record_timing(input timing_fault_t fault,
                                        input realtime observed,minimum);
    if(check_timing && observed<minimum) begin
      frame.timing_faults[fault]=1;
      frame.malformed=1;
    end
  endfunction

  function automatic void commit_bit();
    if($isunknown(sampled_data)) frame.malformed=1;
    if(bit_count<8) begin
      shift[7-bit_count]=sampled_data; bit_count++;
      return;
    end
    bit_count=0;
    if(sampled_data!==1) frame.malformed=1;
    if(byte_count==0) begin
      frame.header=shift; frame.start_byte=shift===8'h01;
      frame.general_call=shift===8'h00;
      frame.ten_bit=shift[7:3]===5'b11110 && shift[0]===0;
      if(frame.ten_bit) frame.address={shift[2:1],8'b0};
      else frame.address={3'b0,shift[7:1]};
      if(!frame.start_byte && shift[0]!==0) frame.malformed=1;
      if(!frame.start_byte && !frame.general_call && !frame.ten_bit &&
         !(shift[7:1] inside {[8:119]})) frame.malformed=1;
      frame.ninth.push_back(sampled_data);
    end else if(byte_count==1 && frame.ten_bit) begin
      frame.address[7:0]=shift;
      frame.ninth.push_back(sampled_data);
    end else if(frame.data.size()<max_payload) begin
      frame.data.push_back(shift);
      frame.ninth.push_back(sampled_data);
    end else begin
      frame.malformed=1; frame.overflow=1;
    end
    byte_count++;
  endfunction

  function automatic void publish_segment(input bit restart,input bit abort_segment=0);
    segment snapshot;
    if(frame==null) return;
    frame.finished=$realtime; frame.repeated_end=restart; frame.aborted=abort_segment;
    if(bit_count || !byte_count || (frame.ten_bit && byte_count<2)) frame.malformed=1;
    if(frame.start_byte) begin
      if(frame.restarted || byte_count!=1 || !restart) frame.malformed=1;
      preamble_seen=!frame.malformed && !abort_segment;
    end
    if(target_enabled && !frame.malformed && !abort_segment && !frame.start_byte) begin
      if(frame.general_call) begin
        if(frame.data.size()==1 &&
           ((frame.data[0]===8'h06 && general_reset) || (frame.data[0]===8'h04 && general_program))) begin
          frame.software_reset=frame.data[0]===8'h06;
          if(frame.software_reset) software_resets++;
          if(strap_valid) begin
            address=strap_address; address_programs++; frame.address_programmed=1;
          end
          snapshot=new frame; void'(received.try_put(snapshot));
        end
      end else if(frame.ten_bit==target_ten && frame.address===address) begin
        snapshot=new frame; void'(received.try_put(snapshot));
      end
    end
    void'(observed.try_put(frame));
    frame=null;
  endfunction

  always @(rst_n or uscl or usda) begin
    bit data_changed,fell,rose;
    data_changed=((last_data===1 && usda===0) || (last_data===0 && usda===1));
    fell=last_clock===1 && uscl===0;
    rose=last_clock===0 && uscl===1;
    if(rst_n!==1) begin
      publish_segment(0,1);
      address=reset_address; software_resets=0; address_programs=0;
      pending_bit=0; preamble_seen=0;
      saw_stop=0; saw_fall=0; saw_data_rise=0;
      data_change_at=$realtime;
    end else if(uscl===1 && last_clock===1 && data_changed) begin
      bit restarted;
      bit restart_too_soon;
      restarted=frame!=null;
      restart_too_soon=restarted && (!pending_bit || $realtime-rise_at<50ns);
      if(restarted && usda===1) begin
        if(!pending_bit) record_timing(UFM_STOP_SETUP,0,50ns);
        else record_timing(UFM_STOP_SETUP,$realtime-rise_at,50ns);
      end
      pending_bit=0;
      publish_segment(usda===0);
      if(usda===0) begin
        frame=new(); frame.started=$realtime;
        frame.restarted=restarted; frame.after_start_byte=preamble_seen;
        byte_count=0; bit_count=0; shift=0;
        if(restart_too_soon) record_timing(UFM_RESTART_SETUP,0,50ns);
        if(!restarted && saw_stop) record_timing(UFM_BUS_FREE,$realtime-last_stop_at,80ns);
        saw_fall=0; saw_data_rise=0;
      end else begin
        preamble_seen=0;
        saw_stop=1; last_stop_at=$realtime;
      end
    end else if(frame!=null) begin
      if($isunknown({uscl,usda})) frame.malformed=1;
      if(rose) begin
        if(saw_fall) record_timing(UFM_LOW_TIME,$realtime-fall_at,50ns);
        rise_at=$realtime;
        data_setup_at_rise=data_changed?0:$realtime-data_change_at;
        sampled_data=usda; pending_bit=1;
      end
      if(fell) begin
        if(!saw_fall) record_timing(UFM_START_HOLD,$realtime-frame.started,50ns);
        if(pending_bit) begin
          record_timing(UFM_HIGH_TIME,$realtime-rise_at,50ns);
          record_timing(UFM_DATA_SETUP,data_setup_at_rise,30ns);
          if(saw_data_rise) record_timing(UFM_PERIOD,rise_at-prior_data_rise_at,200ns);
          prior_data_rise_at=rise_at; saw_data_rise=1;
          commit_bit();
          pending_bit=0;
        end
        fall_at=$realtime; saw_fall=1;
      end
      if(data_changed && uscl===0 && saw_fall)
        record_timing(UFM_DATA_HOLD,$realtime-fall_at,10ns);
    end
    if(data_changed) data_change_at=$realtime;
    last_clock=uscl; last_data=usda;
  end
endinterface
