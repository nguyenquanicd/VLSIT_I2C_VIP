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
endinterface
