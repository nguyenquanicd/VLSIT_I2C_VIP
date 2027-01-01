// SPDX-License-Identifier: Apache-2.0
interface i2c_smb_suspend_if(input logic rst_n,scl,sda,
    output wire smbsus_n,scl_low,sda_low);
  timeunit 1ns; timeprecision 1ps;

  bit suspended,hold_scl,hold_sda,transition_active;
  bit powered_suspend,bus_busy;
  bit wake_on_start;
  time wake_delay;
  longint unsigned wake_requests;
  logic previous_sda;

  assign smbsus_n=!(rst_n===1'b1 && suspended);
  assign scl_low=rst_n===1'b1 && hold_scl;
  assign sda_low=rst_n===1'b1 && hold_sda;

  always @(negedge rst_n) begin
    suspended=0;
    hold_scl=0;
    hold_sda=0;
    powered_suspend=0;
    bus_busy=0;
    wake_requests=0;
  end

  task automatic enter_suspend(input bit keep_bus_powered,
      input time sus_to_scl,scl_to_sda,output bit accepted);
    accepted=0;
    if(rst_n!==1'b1 || suspended || transition_active || bus_busy ||
       scl!==1'b1 || sda!==1'b1 || $isunknown({sus_to_scl,scl_to_sda})) return;
    transition_active=1;
    powered_suspend=keep_bus_powered;
    suspended=1;
    wait(smbsus_n===1'b0 || rst_n!==1'b1);
    if(!keep_bus_powered && rst_n===1'b1) begin
      fork begin
        fork
          begin
            if(sus_to_scl) #(sus_to_scl);
            hold_scl=1;
            wait(scl===1'b0);
            if(scl_to_sda) #(scl_to_sda);
            hold_sda=1;
          end
          wait(rst_n!==1'b1);
        join_any
        disable fork;
      end join
    end
    accepted=rst_n===1'b1 && suspended;
    transition_active=0;
  endtask

  task automatic resume(input time delay_to_resume,output bit accepted);
    accepted=0;
    if(rst_n!==1'b1 || !suspended || transition_active || $isunknown(delay_to_resume)) return;
    transition_active=1;
    fork begin
      fork
        begin
          if(delay_to_resume) #(delay_to_resume);
          if(!powered_suspend) begin
            hold_sda=0;
            wait(sda===1'b1);
            hold_scl=0;
            wait(scl===1'b1);
          end
          suspended=0;
          wait(smbsus_n===1'b1 || rst_n!==1'b1);
          accepted=rst_n===1'b1;
        end
        wait(rst_n!==1'b1);
      join_any
      disable fork;
    end join
    transition_active=0;
  endtask

  // A START on a powered bus can originate from an always-on controller.
  always @(sda) begin
    if(rst_n===1'b1 && scl===1'b1) begin
      if(previous_sda===1'b0 && sda===1'b1) bus_busy=0;
      if(previous_sda===1'b1 && sda===1'b0) begin
        bus_busy=1;
        if(suspended && powered_suspend && wake_on_start && !transition_active) begin
          fork
            begin
              automatic bit resumed;
              wake_requests++;
              resume(wake_delay,resumed);
            end
          join_none
        end
      end
    end
    previous_sda=sda;
  end
endinterface
