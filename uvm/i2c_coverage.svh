class i2c_coverage extends uvm_subscriber #(i2c_sample);
  `uvm_component_utils(i2c_coverage)
  covergroup pin_cg with function sample(logic drive_bit, logic sense_bit);
    option.per_instance=1;
    drive_cp: coverpoint drive_bit;
    sense_cp: coverpoint sense_bit;
    pair: cross drive_cp,sense_cp;
  endgroup
  function new(string name,uvm_component parent);
    super.new(name,parent); pin_cg=new;
  endfunction
  function void write(i2c_sample t);
    pin_cg.sample(t.scl_low,t.scl);
  endfunction
endclass

class i2c_transfer_coverage extends uvm_subscriber #(i2c_transfer);
  `uvm_component_utils(i2c_transfer_coverage)
  typedef i2c_transfer item_t;
  // COV-I2C-OUTCOME
  covergroup outcomes with function sample(bit aborted,bit malformed);
    option.per_instance=1;
    reset_abort: coverpoint aborted;
    invalid_frame: coverpoint malformed;
  endgroup
  // COV-I2C-MODES
  covergroup modes with function sample(item_t x,int unsigned n);
    option.per_instance=1;
    span: coverpoint n {
      bins zero={0}; bins single={1}; bins short_block={[2:4]};
      bins medium_block={[5:16]}; bins long_block={[17:$]};
    }
    cp_read_en: coverpoint x.read_en { option.auto_bin_max=16; }
    cp_ten_bit: coverpoint x.ten_bit { option.auto_bin_max=16; }
    cp_restarted: coverpoint x.restarted { option.auto_bin_max=16; }
    cp_repeated_end: coverpoint x.repeated_end { option.auto_bin_max=16; }
    cp_header_ack: coverpoint x.header_ack { option.auto_bin_max=16; }
    by_length: cross cp_read_en,span;
    by_ten_bit: cross cp_read_en,cp_ten_bit;
    by_restarted: cross cp_read_en,cp_restarted;
    by_repeated_end: cross cp_read_en,cp_repeated_end;
    by_header_ack: cross cp_read_en,cp_header_ack;
  endgroup
  covergroup beats with function sample(logic value);
    option.per_instance=1;
    ack_bit: coverpoint value { option.auto_bin_max=2; }
  endgroup
  function new(string name,uvm_component parent);
    super.new(name,parent);
    outcomes=new();
    modes=new();
    beats=new();
  endfunction
  virtual function void write(item_t t);
    outcomes.sample(t.aborted_by_reset,t.malformed);
    if(t.aborted_by_reset || t.malformed) return;
    modes.sample(t,t.words.size());
    foreach(t.ninth[i]) beats.sample(t.ninth[i]);
  endfunction
endclass
