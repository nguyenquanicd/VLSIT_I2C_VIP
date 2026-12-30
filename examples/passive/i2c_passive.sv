package i2c_passive_pkg;
  timeunit 1ns; timeprecision 1ps;
  import uvm_pkg::*;
  import i2c_vip_pkg::*;
  `include "uvm_macros.svh"
  class i2c_passive extends uvm_env;
    `uvm_component_utils(i2c_passive)
    i2c_agent agent;
    function new(string name,uvm_component parent); super.new(name,parent); endfunction
    function void build_phase(uvm_phase phase);
      i2c_cfg cfg;
      super.build_phase(phase);
      cfg=new();
      if(!uvm_config_db #(virtual i2c_if)::get(this,"","vif",cfg.vif))
        `uvm_fatal("VIF","Set vif at the environment instance")
      cfg.mode=UVM_PASSIVE;
      uvm_config_db #(i2c_cfg)::set(this,"agent","cfg",cfg);
      agent=i2c_agent::type_id::create("agent",this);
    endfunction
    
  endclass
endpackage
