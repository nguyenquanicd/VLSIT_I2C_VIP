// SPDX-License-Identifier: Apache-2.0

module i2c_mode_clock #(parameter int HZ=100000)(output bit clk);
  timeunit 1ns; timeprecision 1ps;
  initial begin
    if(HZ<=0) $fatal(1,"I2C rate");
    forever #(1e9/(6.0*HZ)) clk=!clk;
  end
endmodule
