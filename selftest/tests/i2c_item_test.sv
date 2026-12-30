module i2c_item_test;
  timeunit 1ns; timeprecision 1ps;
  import i2c_vip_pkg::*;
  initial begin
    i2c_item item;
    item=new();
    if ({item.addr, item.data, item.read_en} !== 16'd16714)
      $fatal(1,"Default request changed");
  end
endmodule
