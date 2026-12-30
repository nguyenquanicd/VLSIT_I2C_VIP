// SPDX-License-Identifier: Apache-2.0
class i2c_block_seq extends uvm_sequence #(i2c_item);
  `uvm_object_utils(i2c_block_seq)
  i2c_cfg cfg;
  i2c_item last_item;
  rand int unsigned count;
  rand bit [31:0] payload[];
  constraint shape { payload.size()==count; }
  bit prepared;

  rand bit [9:0] address;
  rand bit ten;
  rand int unsigned reads;
  constraint legal {
    count inside {[1:64]}; reads<=count; !ten -> address inside {[8:119]};
  }

  function new(string name="i2c_block_seq");
    super.new(name);
  endfunction
  function void post_randomize();
    prepared=1;
  endfunction
  virtual function void configure_item(i2c_item q);
    q.opt_addr=address; q.opt_ten_bit=ten; q.opt_read_count=reads;
  endfunction
  virtual task body();
    i2c_item q;
    if(!uvm_config_db #(i2c_cfg)::get(get_sequencer(),"","cfg",cfg))
      `uvm_fatal("I2C_SEQ","Missing sequencer configuration")
    if(!prepared) begin
      if(!this.randomize()) `uvm_fatal("I2C_SEQ","Inconsistent constraints")
    end
    prepared=0;
    q=i2c_item::type_id::create("block");
    start_item(q);
    q.extended_mode=1;
    foreach(payload[k]) q.words.push_back(payload[k] & 32'hff);
    configure_item(q);
    finish_item(q);
    last_item=q;
  endtask
endclass

class i2c_read_seq extends i2c_block_seq;
  `uvm_object_utils(i2c_read_seq)
  constraint variant { reads==count; }
  function new(string name="i2c_read_seq");
    super.new(name);
  endfunction
endclass

class i2c_write_seq extends i2c_block_seq;
  `uvm_object_utils(i2c_write_seq)
  constraint variant { reads==0; }
  function new(string name="i2c_write_seq");
    super.new(name);
  endfunction
endclass

class i2c_combined_seq extends i2c_block_seq;
  `uvm_object_utils(i2c_combined_seq)
  constraint variant { reads>0; reads<count; }
  function new(string name="i2c_combined_seq");
    super.new(name);
  endfunction
endclass

class i2c_ten_bit_seq extends i2c_block_seq;
  `uvm_object_utils(i2c_ten_bit_seq)
  constraint variant { ten==1; }
  function new(string name="i2c_ten_bit_seq");
    super.new(name);
  endfunction
endclass

class i2c_seven_bit_seq extends i2c_block_seq;
  `uvm_object_utils(i2c_seven_bit_seq)
  constraint variant { ten==0; }
  function new(string name="i2c_seven_bit_seq");
    super.new(name);
  endfunction
endclass

class i2c_error_seq extends uvm_sequence #(i2c_item);
  `uvm_object_utils(i2c_error_seq)
  i2c_item last_item;
  function new(string name="i2c_error_seq");
    super.new(name);
  endfunction
  virtual task body();
    last_item=i2c_item::type_id::create("fault");
    start_item(last_item);
    last_item.inj=i2c_item::UNKNOWN_ENABLE;
    last_item.exp_chk_id=i2c_chk_pkg::FAULT_ID;
    finish_item(last_item);
  endtask
endclass
