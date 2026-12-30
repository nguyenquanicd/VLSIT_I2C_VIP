`include "i2c_defines.svh"
package i2c_chk_pkg;
  timeunit 1ns; timeprecision 1ps;
  localparam string CHECK_ID = `I2C_VIP_CHECK_ID;
  localparam string FAULT_ID="I2C_UNKNOWN_ENABLE";
endpackage
