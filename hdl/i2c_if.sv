// SPDX-License-Identifier: Apache-2.0
package i2c_service_types;
  timeunit 1ns; timeprecision 1ps;
  localparam int unsigned SMB_STATUS_SUSPENDED=13;
typedef enum {QUICK_WRITE,QUICK_READ,SEND_BYTE,RECEIVE_BYTE,WRITE_BYTE,WRITE_WORD,
              READ_BYTE,READ_WORD,PROCESS_CALL,BLOCK_WRITE,BLOCK_READ,
              BLOCK_PROCESS_CALL,HOST_NOTIFY,ALERT_RESPONSE,
              WRITE_32,READ_32,WRITE_64,READ_64} smb_op_t;

  typedef struct packed {
    bit [6:0] address;
    bit low_bit;
  } smb_alert_reply_t;

  class smb_clock_plan;
    time extra_low[$];
    time limit=0;
    time used=0;
    bit owns_bus;
    time stop_data_timeout=0,reset_clock_hold=0,stop_recovery_timeout=0;
    time bus_free_time=0,bus_idle_high_time=0,bus_admission_timeout=0;
    bit forcing_clock_reset;
  endclass
endpackage

interface i2c_if(input logic clk, rst_n);
  timeunit 1ns; timeprecision 1ps;
  import i2c_service_types::smb_clock_plan;
  // Only the active agent calls idle and transfer. Wire inputs to external pins.
  logic scl_low;
  logic sda_low;
  wire scl;
  wire sda;
  wire smbalert_n;
  wire smbsus_n;
  bit smb_suspend_aware;
  wire hs_scl_current_source;
  modport peer(input scl_low, sda_low, hs_scl_current_source, output scl, sda);
  int unsigned phase_ticks=1;
  time synchronized_low_time=0,synchronized_high_time=0;
  bit hs_payload_clock;
  bit hs_rise_assist_armed;
  // Ordinary Hs bits can assist from release. After a boundary that permits stretching,
  // wait for the passive pull-up to raise the resolved clock before adding current.
  assign hs_scl_current_source = (rst_n === 1'b1) && hs_payload_clock &&
                                 (scl_low === 1'b0) && (hs_rise_assist_armed || scl === 1'b1);
  realtime clock_low_at,bit_high_at;
  always @(scl) if(scl===0) clock_low_at=$realtime;

  function automatic bit configure_clock_synchronization(input time low_time,high_time);
    if($isunknown({low_time,high_time}) || ((low_time==0)!=(high_time==0))) return 0;
    synchronized_low_time=low_time;
    synchronized_high_time=high_time;
    return 1;
  endfunction

  function automatic bit synchronize_bit_clock();
    return !hs_payload_clock && synchronized_low_time!=0 && synchronized_high_time!=0;
  endfunction
  task automatic tick(); repeat(phase_ticks) @(negedge clk); endtask
  task automatic sample_edge(); @(posedge clk); endtask
  task automatic wait_high();
    do tick(); while(scl!==1);
    if(hs_payload_clock) hs_rise_assist_armed=1;
  endtask
  time smb_controller_extra_low[$];
  time smb_controller_stretch_limit=0;
  longint unsigned smb_controller_limited_phases=0;
  bit smb_controller_extending;
  wire smb_monitor_controller_extra_low,smb_monitor_target_stretch_low;

  task automatic release_scl(input smb_clock_plan plan=null);
    time extension,remaining;
    if(plan!=null && plan.extra_low.size()) begin
      extension=plan.extra_low.pop_front();
      if(plan.limit) begin
        remaining=plan.limit-plan.used;
        if(extension>remaining) begin
          extension=remaining;
          smb_controller_limited_phases++;
        end
        plan.used+=extension;
      end
      if(extension) begin
        smb_controller_extending=1;
        #(extension);
        smb_controller_extending=0;
      end
    end
    scl_low=0;
  endtask

  task automatic start_clocked_bit(input bit v,output logic q,input smb_clock_plan plan=null);
    realtime remaining;
    sda_low=!v;
    if(synchronize_bit_clock()) begin
      remaining=synchronized_low_time-($realtime-clock_low_at);
      if(remaining>0.0) #(remaining);
      release_scl(plan);
      wait(scl===1);
      bit_high_at=$realtime;
      #1ps;
      q=scl===1?sda:1'bx;
    end else begin
      tick(); release_scl(plan); wait_high(); q=sda;
    end
  endtask

  task automatic finish_clocked_bit(input bit stretch_next=0);
    realtime remaining,low_started;
    if(stretch_next) hs_rise_assist_armed=0;
    if(!synchronize_bit_clock()) begin scl_low=1; tick(); return; end
    remaining=synchronized_high_time-($realtime-bit_high_at);
    if(scl===1 && remaining>0.0) begin
      fork begin
        fork
          #(remaining);
          wait(scl!==1);
        join_any
        disable fork;
      end join
      #0;
    end
    low_started=scl===0?clock_low_at:$realtime;
    scl_low=1;
    // Change SDA near the middle of the locally configured LOW interval.
    remaining=synchronized_low_time/2.0-($realtime-low_started);
    if(remaining>0.0) #(remaining);
  endtask

  task automatic cycle_bit(input bit v,output logic q,input smb_clock_plan plan=null);
    start_clocked_bit(v,q,plan);
    finish_clocked_bit();
  endtask
  task automatic send_byte(input bit [7:0] v,output logic ack);
    logic tmp;
    for(int i=7;i>=0;i--) cycle_bit(v[i],tmp);
    cycle_bit(1,ack);
  endtask
  task automatic idle();
    smb_controller_extending=0;
    hs_payload_clock=0;
    hs_rise_assist_armed=0;
    scl_low='0; sda_low='0; phase_ticks=1; 
  endtask
  task automatic transfer(
    input bit [6:0] addr,
    input bit [7:0] data,
    input bit read_en,
    output logic [31:0] result);
    logic ack;
    result='0;
    wait_high(); if(sda!==1) $fatal(1,"I2C busy");
    sda_low=1; tick(); scl_low=1;
    send_byte({addr,read_en},ack);
    if(ack!==0) $error("I2C address NACK");
    else if(read_en) begin
      for(int i=7;i>=0;i--) cycle_bit(1,result[i]);
      cycle_bit(1,ack);
    end else begin
      send_byte(data,ack); if(ack!==0) $error("I2C data NACK");
    end
    sda_low=1; tick(); scl_low=0; wait_high(); sda_low=0; tick();
  endtask
  clocking mon @(posedge clk);
    default input #1step;
    input rst_n, scl_low, sda_low, scl, sda;
    input smb_monitor_controller_extra_low,smb_monitor_target_stretch_low;
  endclocking
  i2c_checker u_checker (.*);
  `include "i2c_block.svh"
endinterface
