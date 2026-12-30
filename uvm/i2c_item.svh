class i2c_item extends uvm_sequence_item;
  `uvm_object_utils(i2c_item)
  rand bit [6:0] addr;
  rand bit [7:0] data;
  rand bit read_en;
  logic [31:0] result;
  bit aborted;
  function new(string name="i2c_item");
    super.new(name);
    addr=32; data=165;
  endfunction
endclass

class i2c_sample extends uvm_sequence_item;
  `uvm_object_utils(i2c_sample)
  logic scl_low;
  logic sda_low;
  logic scl;
  logic sda;
  time stamp;
  function new(string name="i2c_sample"); super.new(name); endfunction
endclass
