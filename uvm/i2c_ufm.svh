// SPDX-License-Identifier: Apache-2.0
class i2c_ufm_item extends uvm_sequence_item;
  int unsigned addresses[$],lengths[$];
  bit ten[$],start_byte;
  logic [7:0] payload[$];
  i2c_ufm_pkg::timing_t timing=i2c_ufm_pkg::DEFAULT_TIMING;
  typedef i2c_ufm_pkg::status_t ufm_status_t;
  ufm_status_t status=i2c_ufm_pkg::UFM_INVALID;
  int unsigned completed;

  `uvm_object_utils_begin(i2c_ufm_item)
    `uvm_field_queue_int(addresses,UVM_DEFAULT)
    `uvm_field_queue_int(lengths,UVM_DEFAULT)
    `uvm_field_queue_int(ten,UVM_DEFAULT)
    `uvm_field_queue_int(payload,UVM_DEFAULT)
    `uvm_field_int(start_byte,UVM_DEFAULT)
    `uvm_field_int(timing,UVM_DEFAULT)
    `uvm_field_enum(ufm_status_t,status,UVM_DEFAULT)
    `uvm_field_int(completed,UVM_DEFAULT)
  `uvm_object_utils_end

  function new(string name="i2c_ufm_item");
    super.new(name);
  endfunction
endclass

class i2c_ufm_seq extends uvm_sequence #(i2c_ufm_item);
  `uvm_object_utils(i2c_ufm_seq)
  i2c_ufm_item command;
  function new(string name="i2c_ufm_seq");
    super.new(name);
    command=i2c_ufm_item::type_id::create("command");
  endfunction
  virtual task body();
    if(command==null) `uvm_fatal("I2C_UFM","Missing command")
    start_item(command);
    finish_item(command);
  endtask
endclass

class i2c_ufm_driver extends uvm_driver #(i2c_ufm_item);
  `uvm_component_utils(i2c_ufm_driver)
  virtual i2c_ufm_controller_if vif;

  function new(string name,uvm_component parent);
    super.new(name,parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db #(virtual i2c_ufm_controller_if)::get(this,"","vif",vif) || vif==null)
      `uvm_fatal("I2C_UFM","Missing push-pull controller interface")
  endfunction
  virtual task run_phase(uvm_phase phase);
    i2c_ufm_item req;
    forever begin
      seq_item_port.get_next_item(req);
      vif.write_chain(req.addresses,req.ten,req.lengths,req.payload,
                      req.completed,req.status,req.start_byte,req.timing);
      seq_item_port.item_done();
    end
  endtask
endclass

class i2c_ufm_monitor extends uvm_monitor;
  `uvm_component_utils(i2c_ufm_monitor)
  virtual i2c_ufm_rx_if vif;
  uvm_analysis_port #(i2c_ufm_pkg::segment) transfers;

  function new(string name,uvm_component parent);
    super.new(name,parent);
    transfers=new("transfers",this);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db #(virtual i2c_ufm_rx_if)::get(this,"","vif",vif) || vif==null)
      `uvm_fatal("I2C_UFM","Missing receive-only interface")
  endfunction
  virtual task run_phase(uvm_phase phase);
    i2c_ufm_pkg::segment frame;
    forever begin
      vif.observed.get(frame);
      transfers.write(frame);
    end
  endtask
endclass

class i2c_ufm_agent extends uvm_agent;
  `uvm_component_utils(i2c_ufm_agent)
  uvm_sequencer #(i2c_ufm_item) sequencer;
  i2c_ufm_driver driver;
  i2c_ufm_monitor monitor;

  function new(string name,uvm_component parent);
    super.new(name,parent);
  endfunction
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    monitor=i2c_ufm_monitor::type_id::create("monitor",this);
    if(get_is_active()==UVM_ACTIVE) begin
      sequencer=new("sequencer",this);
      driver=i2c_ufm_driver::type_id::create("driver",this);
    end
  endfunction
  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if(driver!=null) driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction
endclass
