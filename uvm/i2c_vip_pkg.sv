package i2c_vip_pkg;
  timeunit 1ns; timeprecision 1ps;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  `include "i2c_item.svh"
  `include "i2c_cfg.svh"
  `include "i2c_services.svh"
  `include "i2c_driver.svh"
  `include "i2c_monitor.svh"
  `include "i2c_coverage.svh"
  `include "i2c_agent.svh"
  `include "i2c_seq.svh"
  `include "i2c_library.svh"
  `include "i2c_responder.svh"
  `include "i2c_ufm.svh"
endpackage
