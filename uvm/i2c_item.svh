class i2c_item extends uvm_sequence_item;
  `uvm_object_utils(i2c_item)
  rand bit [6:0] addr;
  rand bit [7:0] data;
  rand bit read_en;
  logic [31:0] result;
  bit aborted;
  bit extended_mode;
  logic [31:0] words[$], masks[$], responses[$];
  int unsigned status;
  int unsigned opt_addr = 32;
  int unsigned opt_ten_bit = 0;
  int unsigned opt_read_count = 0;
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
