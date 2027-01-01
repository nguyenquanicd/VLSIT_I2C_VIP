// SPDX-License-Identifier: Apache-2.0
// Commands execute in the active driver under its reset and timeout policy.
virtual class i2c_service_item extends i2c_item;
  function new(string name="i2c_service_item");
    super.new(name);
    extended_mode=1;
  endfunction
  pure virtual task execute(virtual i2c_if bus);
endclass

class i2c_service_seq #(type CMD=i2c_item) extends uvm_sequence #(i2c_item);
  typedef i2c_service_seq #(CMD) self_t;
  `uvm_object_param_utils(self_t)
  CMD command;
  function new(string name="i2c_service_seq");
    super.new(name);
    command=CMD::type_id::create("command");
  endfunction
  virtual task body();
    if(command==null) `uvm_fatal("SERVICE","Missing command")
    start_item(command);
    finish_item(command);
  endtask
endclass

class i2c_clear_bus_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_clear_bus_cmd)
  int unsigned p_budget, p_pulses;
  bit p_released; // output
  function new(string name="i2c_clear_bus_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_clear_bus_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_budget=src.p_budget;
    p_pulses=src.p_pulses;
    p_released=src.p_released;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_clear_bus_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_budget!==other.p_budget || p_pulses!==other.p_pulses || p_released!==other.p_released) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    if(p_budget!==0) bus.clear_bus_bounded(p_budget,p_released,p_pulses,status);
    else begin
      p_pulses=0;
      bus.clear_bus(p_released);
      status=p_released?0:2;
    end
  endtask
endclass
typedef i2c_service_seq #(i2c_clear_bus_cmd) i2c_clear_bus_seq;

class i2c_smbus_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_smbus_cmd)
  i2c_service_types::smb_op_t p_op; // input
  bit [6:0] p_target; // input
  byte unsigned p_cmd; // input
  byte unsigned p_outgoing[$]; // input
  bit p_use_pec; // input
  byte unsigned p_incoming[$]; // output
  int unsigned p_status; // output
  function new(string name="i2c_smbus_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_smbus_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_op=src.p_op;
    p_target=src.p_target;
    p_cmd=src.p_cmd;
    p_outgoing=src.p_outgoing;
    p_use_pec=src.p_use_pec;
    p_incoming=src.p_incoming;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_smbus_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_op!==other.p_op) return 0;
    if(p_target!==other.p_target) return 0;
    if(p_cmd!==other.p_cmd) return 0;
    if(p_outgoing!==other.p_outgoing) return 0;
    if(p_use_pec!==other.p_use_pec) return 0;
    if(p_incoming!==other.p_incoming) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.smbus(p_op,
      p_target,
      p_cmd,
      p_outgoing,
      p_use_pec,
      p_incoming,
      p_status);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_smbus_cmd) i2c_smbus_seq;

class i2c_smb_alert_drain_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_smb_alert_drain_cmd)
  bit p_use_alert_pin=1,p_pec=0;
  int unsigned p_max_responses=16;
  time p_budget=10ms;
  i2c_service_types::smb_alert_reply_t p_records[$];
  int unsigned p_status;

  function new(string name="i2c_smb_alert_drain_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_smb_alert_drain_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_use_alert_pin=src.p_use_alert_pin; p_pec=src.p_pec;
    p_max_responses=src.p_max_responses; p_budget=src.p_budget;
    p_records=src.p_records; p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_smb_alert_drain_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    return p_use_alert_pin==other.p_use_alert_pin && p_pec==other.p_pec &&
           p_max_responses==other.p_max_responses && p_budget===other.p_budget &&
           p_records===other.p_records && p_status==other.p_status &&
           super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.smb_alert_drain(p_use_alert_pin,p_pec,p_max_responses,p_budget,p_records,p_status);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_smb_alert_drain_cmd) i2c_smb_alert_drain_seq;

class i2c_smb_deadline_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_smb_deadline_cmd)
  i2c_service_types::smb_op_t p_op; // input
  bit [6:0] p_target; // input
  byte unsigned p_cmd; // input
  byte unsigned p_payload[$]; // input
  bit p_pec; // input
  time p_budget; // input
  byte unsigned p_result[$]; // output
  int unsigned p_status; // output
  function new(string name="i2c_smb_deadline_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_smb_deadline_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_op=src.p_op;
    p_target=src.p_target;
    p_cmd=src.p_cmd;
    p_payload=src.p_payload;
    p_pec=src.p_pec;
    p_budget=src.p_budget;
    p_result=src.p_result;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_smb_deadline_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_op!==other.p_op) return 0;
    if(p_target!==other.p_target) return 0;
    if(p_cmd!==other.p_cmd) return 0;
    if(p_payload!==other.p_payload) return 0;
    if(p_pec!==other.p_pec) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_result!==other.p_result) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.smb_deadline(p_op,
      p_target,
      p_cmd,
      p_payload,
      p_pec,
      p_budget,
      p_result,
      p_status);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_smb_deadline_cmd) i2c_smb_deadline_seq;

class i2c_named_command_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_named_command_cmd)
  string p_key; // input
  bit [6:0] p_addr; // input
  byte unsigned p_payload[$]; // input
  time p_budget; // input
  byte unsigned p_result[$]; // output
  int unsigned p_status; // output
  function new(string name="i2c_named_command_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_named_command_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_key=src.p_key;
    p_addr=src.p_addr;
    p_payload=src.p_payload;
    p_budget=src.p_budget;
    p_result=src.p_result;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_named_command_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_key!==other.p_key) return 0;
    if(p_addr!==other.p_addr) return 0;
    if(p_payload!==other.p_payload) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_result!==other.p_result) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.named_command(p_key,
      p_addr,
      p_payload,
      p_budget,
      p_result,
      p_status);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_named_command_cmd) i2c_named_command_seq;

class i2c_arp_discover_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_arp_discover_cmd)
  bit [6:0] p_pool[$]; // input
  time p_budget; // input
  bit [127:0] p_devices[bit [6:0]]; // output
  int unsigned p_status; // output
  function new(string name="i2c_arp_discover_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_arp_discover_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_pool=src.p_pool;
    p_budget=src.p_budget;
    p_devices=src.p_devices;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_arp_discover_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_pool!==other.p_pool) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_devices.num()!=other.p_devices.num()) return 0;
    foreach(p_devices[k]) if(!other.p_devices.exists(k) || p_devices[k]!==other.p_devices[k]) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.arp_discover(p_pool,
      p_budget,
      p_devices,
      p_status);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_arp_discover_cmd) i2c_arp_discover_seq;

class i2c_arp_allocate_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_arp_allocate_cmd)
  bit[6:0] p_candidates[$]; // input
  time p_budget; // input
  bit [127:0] p_devices[bit[6:0]]; // output
  int unsigned p_status; // output
  function new(string name="i2c_arp_allocate_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_arp_allocate_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_candidates=src.p_candidates;
    p_budget=src.p_budget;
    p_devices=src.p_devices;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_arp_allocate_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_candidates!==other.p_candidates) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_devices.num()!=other.p_devices.num()) return 0;
    foreach(p_devices[k]) if(!other.p_devices.exists(k) || p_devices[k]!==other.p_devices[k]) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.arp_allocate(p_candidates,
      p_budget,
      p_devices,
      p_status);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_arp_allocate_cmd) i2c_arp_allocate_seq;

class i2c_arp_inventory_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_arp_inventory_cmd)
  bit[127:0] p_allowed; // input
  bit[127:0] p_occupied; // input
  time p_budget; // input
  bit[127:0] p_assigned[bit[6:0]]; // output
  int unsigned p_status; // output
  function new(string name="i2c_arp_inventory_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_arp_inventory_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_allowed=src.p_allowed;
    p_occupied=src.p_occupied;
    p_budget=src.p_budget;
    p_assigned=src.p_assigned;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_arp_inventory_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_allowed!==other.p_allowed) return 0;
    if(p_occupied!==other.p_occupied) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_assigned.num()!=other.p_assigned.num()) return 0;
    foreach(p_assigned[k]) if(!other.p_assigned.exists(k) || p_assigned[k]!==other.p_assigned[k]) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.arp_inventory(p_allowed,
      p_occupied,
      p_budget,
      p_assigned,
      p_status);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_arp_inventory_cmd) i2c_arp_inventory_seq;

class i2c_arp_enumerate_cmd extends i2c_service_item;
  time p_budget=10ms;
  bit [127:0] p_devices[bit [6:0]];
  logic [127:0] p_stopped_uid;
  logic [6:0] p_stopped_address;

  `uvm_object_utils_begin(i2c_arp_enumerate_cmd)
    `uvm_field_int(p_budget,UVM_DEFAULT)
    `uvm_field_int(p_stopped_uid,UVM_DEFAULT)
    `uvm_field_int(p_stopped_address,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="i2c_arp_enumerate_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_arp_enumerate_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_devices=src.p_devices;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_arp_enumerate_cmd other;
    if(!$cast(other,rhs) || other==null || p_devices.num()!=other.p_devices.num()) return 0;
    foreach(p_devices[i])
      if(!other.p_devices.exists(i) || p_devices[i]!==other.p_devices[i]) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.arp_enumerate(p_budget,p_devices,p_stopped_uid,p_stopped_address,status);
  endtask
endclass
typedef i2c_service_seq #(i2c_arp_enumerate_cmd) i2c_arp_enumerate_seq;

// Keep a dependent series on one sequencer. Results are independent copies.
class i2c_chain_seq extends uvm_sequence #(i2c_item);
  `uvm_object_utils(i2c_chain_seq)
  i2c_item requests[$],results[$];
  bit stop_on_error=1;
  int first_error;
  function new(string name="i2c_chain_seq");
    super.new(name);
  endfunction
  virtual function void prepare_step(int unsigned index_in_chain,i2c_item q);
  endfunction
  virtual task body();
    i2c_item q;
    first_error=-1;
    results.delete();
    foreach(requests[i]) if(requests[i]==null) `uvm_fatal("CHAIN","Null request")
    if(!requests.size()) return;
    lock();
    foreach(requests[i]) begin
      if(!$cast(q,requests[i].clone()) || q==null)
        `uvm_fatal("CHAIN","Clone failed")
      prepare_step(i,q);
      start_item(q);
      finish_item(q);
      results.push_back(q);
      if(q.completion!=i2c_item::OK) begin
        if(first_error<0) first_error=i;
        if(stop_on_error || q.aborted) break;
      end
    end
    unlock();
  endtask
endclass

class i2c_arp_directed_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_arp_directed_cmd)
  bit [6:0] p_dest; // input
  bit p_reset_device; // input
  time p_budget; // input
  bit [127:0] p_uid; // output
  int unsigned p_status; // output
  function new(string name="i2c_arp_directed_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_arp_directed_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_dest=src.p_dest;
    p_reset_device=src.p_reset_device;
    p_budget=src.p_budget;
    p_uid=src.p_uid;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_arp_directed_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_dest!==other.p_dest) return 0;
    if(p_reset_device!==other.p_reset_device) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_uid!==other.p_uid) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.arp_directed(p_dest,
      p_reset_device,
      p_budget,
      p_uid,
      p_status);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_arp_directed_cmd) i2c_arp_directed_seq;

class i2c_notify_arp_controller_cmd extends i2c_service_item;
  logic [6:0] p_source;
  time p_budget=10ms;
  `uvm_object_utils_begin(i2c_notify_arp_controller_cmd)
    `uvm_field_int(p_source,UVM_DEFAULT)
    `uvm_field_int(p_budget,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="i2c_notify_arp_controller_cmd");
    super.new(name);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.notify_arp_controller(p_source,p_budget,status);
  endtask
endclass
typedef i2c_service_seq #(i2c_notify_arp_controller_cmd) i2c_notify_arp_controller_seq;

class i2c_combined_transfer_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_combined_transfer_cmd)
  bit p_use_pec;
  int p_hs_master=-1;
  int unsigned p_prefix_ticks=1,p_hs_ticks=1;
  bit p_start_byte;
  int unsigned p_addresses[$]; // input
  bit p_ten[$]; // input
  bit p_reads[$]; // input
  int unsigned p_lengths[$]; // input
  logic [7:0] p_outgoing[$]; // input
  int unsigned p_budget; // input
  logic [7:0] p_incoming[$]; // output
  int unsigned p_counts[$]; // output
  int unsigned p_completed; // output
  int unsigned p_status; // output
  function new(string name="i2c_combined_transfer_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_combined_transfer_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_addresses=src.p_addresses;
    p_use_pec=src.p_use_pec;
    p_hs_master=src.p_hs_master;
    p_prefix_ticks=src.p_prefix_ticks; p_hs_ticks=src.p_hs_ticks;
    p_start_byte=src.p_start_byte;
    p_ten=src.p_ten;
    p_reads=src.p_reads;
    p_lengths=src.p_lengths;
    p_outgoing=src.p_outgoing;
    p_budget=src.p_budget;
    p_incoming=src.p_incoming;
    p_counts=src.p_counts;
    p_completed=src.p_completed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_combined_transfer_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_use_pec!==other.p_use_pec || p_hs_master!==other.p_hs_master ||
       p_prefix_ticks!==other.p_prefix_ticks || p_hs_ticks!==other.p_hs_ticks || p_start_byte!==other.p_start_byte) return 0;
    if(p_addresses!==other.p_addresses) return 0;
    if(p_ten!==other.p_ten) return 0;
    if(p_reads!==other.p_reads) return 0;
    if(p_lengths!==other.p_lengths) return 0;
    if(p_outgoing!==other.p_outgoing) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_incoming!==other.p_incoming) return 0;
    if(p_counts!==other.p_counts) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.combined_transfer(p_addresses,
      p_ten,
      p_reads,
      p_lengths,
      p_outgoing,
      p_budget,
      p_incoming,
      p_counts,
      p_completed,
      p_status,p_use_pec,p_hs_master,p_prefix_ticks,p_hs_ticks,p_start_byte);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_combined_transfer_cmd) i2c_combined_transfer_seq;


class i2c_reserved_cmd extends i2c_service_item;
  bit p_device_id;
  bit [6:0] p_target;
  logic [7:0] p_command,p_payload[$];
  int p_hs_master=-1;
  int unsigned p_prefix_ticks=1,p_hs_ticks=1;
  bit p_start_byte;
  int unsigned p_budget,p_acknowledged,p_status;
  logic [23:0] p_identification;
  `uvm_object_utils_begin(i2c_reserved_cmd)
    `uvm_field_int(p_device_id,UVM_DEFAULT)
    `uvm_field_int(p_target,UVM_DEFAULT)
    `uvm_field_int(p_command,UVM_DEFAULT)
    `uvm_field_queue_int(p_payload,UVM_DEFAULT)
    `uvm_field_int(p_hs_master,UVM_DEFAULT)
    `uvm_field_int(p_prefix_ticks,UVM_DEFAULT)
    `uvm_field_int(p_hs_ticks,UVM_DEFAULT)
    `uvm_field_int(p_start_byte,UVM_DEFAULT)
    `uvm_field_int(p_budget,UVM_DEFAULT)
    `uvm_field_int(p_acknowledged,UVM_DEFAULT)
    `uvm_field_int(p_status,UVM_DEFAULT)
    `uvm_field_int(p_identification,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="i2c_reserved_cmd");
    super.new(name);
  endfunction
  virtual task execute(virtual i2c_if bus);
    p_acknowledged=0; p_identification='x;
    if(p_device_id)
      bus.read_device_id(p_target,p_budget,p_identification,p_status,
                         p_hs_master,p_prefix_ticks,p_hs_ticks,p_start_byte);
    else
      bus.general_call(p_command,p_payload,p_budget,p_acknowledged,p_status,
                       p_hs_master,p_prefix_ticks,p_hs_ticks,p_start_byte);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_reserved_cmd) i2c_reserved_seq;

class i2c_retry_combined_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_retry_combined_cmd)
  int unsigned p_addresses[$]; // input
  bit p_ten[$]; // input
  bit p_reads[$]; // input
  int unsigned p_lengths[$]; // input
  logic [7:0] p_outgoing[$]; // input
  int unsigned p_budget; // input
  int unsigned p_backoff[$]; // input
  bit p_retry_address_nack; // input
  bit p_allow_replay; // input
  bit p_use_pec;
  int p_hs_master=-1;
  int unsigned p_prefix_ticks=1,p_hs_ticks=1;
  bit p_start_byte;
  logic [7:0] p_incoming[$]; // output
  int unsigned p_counts[$]; // output
  int unsigned p_completed; // output
  int unsigned p_results[$]; // output
  int unsigned p_segments[$]; // output
  int unsigned p_elapsed_ticks[$]; // output
  int unsigned p_status; // output
  function new(string name="i2c_retry_combined_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_retry_combined_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_addresses=src.p_addresses;
    p_ten=src.p_ten;
    p_reads=src.p_reads;
    p_lengths=src.p_lengths;
    p_outgoing=src.p_outgoing;
    p_budget=src.p_budget;
    p_backoff=src.p_backoff;
    p_retry_address_nack=src.p_retry_address_nack;
    p_allow_replay=src.p_allow_replay;
    p_use_pec=src.p_use_pec;
    p_hs_master=src.p_hs_master;
    p_prefix_ticks=src.p_prefix_ticks; p_hs_ticks=src.p_hs_ticks;
    p_start_byte=src.p_start_byte;
    p_incoming=src.p_incoming;
    p_counts=src.p_counts;
    p_completed=src.p_completed;
    p_results=src.p_results;
    p_segments=src.p_segments;
    p_elapsed_ticks=src.p_elapsed_ticks;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_retry_combined_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_addresses!==other.p_addresses) return 0;
    if(p_ten!==other.p_ten) return 0;
    if(p_reads!==other.p_reads) return 0;
    if(p_lengths!==other.p_lengths) return 0;
    if(p_outgoing!==other.p_outgoing) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_backoff!==other.p_backoff) return 0;
    if(p_retry_address_nack!==other.p_retry_address_nack) return 0;
    if(p_allow_replay!==other.p_allow_replay || p_use_pec!==other.p_use_pec ||
       p_hs_master!==other.p_hs_master ||
       p_prefix_ticks!==other.p_prefix_ticks || p_hs_ticks!==other.p_hs_ticks || p_start_byte!==other.p_start_byte) return 0;
    if(p_incoming!==other.p_incoming) return 0;
    if(p_counts!==other.p_counts) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_results!==other.p_results) return 0;
    if(p_segments!==other.p_segments) return 0;
    if(p_elapsed_ticks!==other.p_elapsed_ticks) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.retry_combined(p_addresses,
      p_ten,
      p_reads,
      p_lengths,
      p_outgoing,
      p_budget,
      p_backoff,
      p_retry_address_nack,
      p_allow_replay,
      p_incoming,
      p_counts,
      p_completed,
      p_results,
      p_segments,
      p_elapsed_ticks,
      p_status,p_hs_master,p_prefix_ticks,p_hs_ticks,p_use_pec,p_start_byte);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_retry_combined_cmd) i2c_retry_combined_seq;


class i2c_arp_managed_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_arp_managed_cmd)
  bit [127:0] p_allowed; // input
  bit [127:0] p_occupied; // input
  time p_budget; // input
  bit [127:0] p_reservations[bit [6:0]]; // input
  bit [127:0] p_assigned[bit [6:0]]; // output
  bit [127:0] p_pending[bit [6:0]]; // output
  bit [127:0] p_missing; // output
  int unsigned p_status; // output
  function new(string name="i2c_arp_managed_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_arp_managed_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_allowed=src.p_allowed;
    p_occupied=src.p_occupied;
    p_budget=src.p_budget;
    p_reservations=src.p_reservations;
    p_assigned=src.p_assigned;
    p_pending=src.p_pending;
    p_missing=src.p_missing;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_arp_managed_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_allowed!==other.p_allowed) return 0;
    if(p_occupied!==other.p_occupied) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_reservations.num()!=other.p_reservations.num()) return 0;
    foreach(p_reservations[k]) if(!other.p_reservations.exists(k) || p_reservations[k]!==other.p_reservations[k]) return 0;
    if(p_assigned.num()!=other.p_assigned.num()) return 0;
    foreach(p_assigned[k]) if(!other.p_assigned.exists(k) || p_assigned[k]!==other.p_assigned[k]) return 0;
    if(p_pending.num()!=other.p_pending.num()) return 0;
    foreach(p_pending[k]) if(!other.p_pending.exists(k) || p_pending[k]!==other.p_pending[k]) return 0;
    if(p_missing!==other.p_missing) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.arp_managed(p_allowed,
      p_occupied,
      p_budget,
      p_reservations,
      p_assigned,
      p_pending,
      p_missing,
      p_status);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_arp_managed_cmd) i2c_arp_managed_seq;


class i2c_arp_release_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_arp_release_cmd)
  bit [6:0] p_addr; // input
  bit [127:0] p_expected_uid; // input
  int unsigned p_status; // output
  function new(string name="i2c_arp_release_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_arp_release_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_addr=src.p_addr;
    p_expected_uid=src.p_expected_uid;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_arp_release_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_addr!==other.p_addr) return 0;
    if(p_expected_uid!==other.p_expected_uid) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.arp_release(p_addr,
      p_expected_uid,
      p_status);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_arp_release_cmd) i2c_arp_release_seq;


class i2c_arp_reconcile_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_arp_reconcile_cmd)
  bit [6:0] p_addr; // input
  time p_budget; // input
  bit [127:0] p_observed; // output
  int unsigned p_status; // output
  function new(string name="i2c_arp_reconcile_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_arp_reconcile_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_addr=src.p_addr;
    p_budget=src.p_budget;
    p_observed=src.p_observed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_arp_reconcile_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_addr!==other.p_addr) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_observed!==other.p_observed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.arp_reconcile(p_addr,
      p_budget,
      p_observed,
      p_status);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_arp_reconcile_cmd) i2c_arp_reconcile_seq;


class i2c_pointer_transfer_cmd extends i2c_service_item;
  `uvm_object_utils(i2c_pointer_transfer_cmd)
  int unsigned p_target; // input
  bit p_ten_bit; // input
  bit p_rd; // input
  longint unsigned p_offset; // input
  int unsigned p_pointer_bytes; // input
  bit p_lsb_first; // input
  longint unsigned p_capacity; // input
  int unsigned p_page_bytes; // input
  int unsigned p_length; // input
  logic [7:0] p_payload[$]; // input
  int unsigned p_budget; // input
  int unsigned p_poll_limit; // input
  int unsigned p_poll_gap; // input
  logic [7:0] p_incoming[$]; // output
  int unsigned p_chunks[$]; // output
  int unsigned p_polls[$]; // output
  int unsigned p_completed; // output
  int unsigned p_elapsed_ticks; // output
  int p_hs_master=-1;
  int unsigned p_prefix_ticks=1,p_hs_ticks=1;
  bit p_start_byte;
  bit p_poll_high_speed=1;
  int unsigned p_status; // output
  function new(string name="i2c_pointer_transfer_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    i2c_pointer_transfer_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_target=src.p_target;
    p_ten_bit=src.p_ten_bit;
    p_rd=src.p_rd;
    p_offset=src.p_offset;
    p_pointer_bytes=src.p_pointer_bytes;
    p_lsb_first=src.p_lsb_first;
    p_capacity=src.p_capacity;
    p_page_bytes=src.p_page_bytes;
    p_length=src.p_length;
    p_payload=src.p_payload;
    p_budget=src.p_budget;
    p_poll_limit=src.p_poll_limit;
    p_poll_gap=src.p_poll_gap;
    p_incoming=src.p_incoming;
    p_chunks=src.p_chunks;
    p_polls=src.p_polls;
    p_completed=src.p_completed;
    p_elapsed_ticks=src.p_elapsed_ticks;
    p_hs_master=src.p_hs_master;
    p_prefix_ticks=src.p_prefix_ticks; p_hs_ticks=src.p_hs_ticks;
    p_start_byte=src.p_start_byte;
    p_poll_high_speed=src.p_poll_high_speed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_pointer_transfer_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_target!==other.p_target) return 0;
    if(p_ten_bit!==other.p_ten_bit) return 0;
    if(p_rd!==other.p_rd) return 0;
    if(p_offset!==other.p_offset) return 0;
    if(p_pointer_bytes!==other.p_pointer_bytes) return 0;
    if(p_lsb_first!==other.p_lsb_first) return 0;
    if(p_capacity!==other.p_capacity) return 0;
    if(p_page_bytes!==other.p_page_bytes) return 0;
    if(p_length!==other.p_length) return 0;
    if(p_payload!==other.p_payload) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_poll_limit!==other.p_poll_limit) return 0;
    if(p_poll_gap!==other.p_poll_gap) return 0;
    if(p_incoming!==other.p_incoming) return 0;
    if(p_chunks!==other.p_chunks) return 0;
    if(p_polls!==other.p_polls) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_elapsed_ticks!==other.p_elapsed_ticks || p_hs_master!==other.p_hs_master ||
       p_prefix_ticks!==other.p_prefix_ticks || p_hs_ticks!==other.p_hs_ticks || p_start_byte!==other.p_start_byte ||
       p_poll_high_speed!==other.p_poll_high_speed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual i2c_if bus);
    bus.pointer_transfer(p_target,
      p_ten_bit,
      p_rd,
      p_offset,
      p_pointer_bytes,
      p_lsb_first,
      p_capacity,
      p_page_bytes,
      p_length,
      p_payload,
      p_budget,
      p_poll_limit,
      p_poll_gap,
      p_incoming,
      p_chunks,
      p_polls,
      p_completed,
      p_elapsed_ticks,
      p_status,p_hs_master,p_prefix_ticks,p_hs_ticks,p_poll_high_speed,p_start_byte);
    status=p_status;
  endtask
endclass
typedef i2c_service_seq #(i2c_pointer_transfer_cmd) i2c_pointer_transfer_seq;
