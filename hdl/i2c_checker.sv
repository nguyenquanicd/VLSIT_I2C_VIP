interface i2c_checker(
  input logic clk,
  input logic rst_n,
  input logic scl_low,
  input logic sda_low,
  input logic scl,
  input logic sda
);
  timeunit 1ns; timeprecision 1ps;
  a_i2c_001: assert property (@(posedge clk) disable iff (rst_n!==1'b1)
    scl_low |-> !scl) else $error(i2c_chk_pkg::CHECK_ID);
  c_i2c_activity: cover property (@(posedge clk) disable iff (rst_n!==1'b1)
    $rose(scl) || (scl && $changed(sda)));
  a_i2c_002: assert property (@(posedge clk) disable iff (rst_n!==1'b1)
     (1) |-> (!$isunknown({scl_low,sda_low}))) else $error(i2c_chk_pkg::FAULT_ID);
   c_i2c_fault_condition: cover property (@(posedge clk) disable iff (rst_n!==1'b1)
     (1));

  // Opt in before releasing reset. These checks assume connected pins.
  bit strict_pins=0;
  a_i2c_pull_sda: assert property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (sda_low) |-> (sda===0)) else $error("I2C_PIN_PULL_SDA");
  c_i2c_pull_sda_trigger: cover property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (sda_low));
  a_i2c_bus: assert property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (1) |-> (!$isunknown({scl,sda}))) else $error("I2C_PIN_BUS");
  c_i2c_bus_trigger: cover property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (1));
endinterface
