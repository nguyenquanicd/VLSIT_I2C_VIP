class i2c_cfg extends uvm_object;
  `uvm_object_utils(i2c_cfg)
  virtual i2c_if vif;
  uvm_active_passive_enum mode=UVM_PASSIVE;
  int unsigned max_cycles=200000;
  int unsigned drain_time_ns=0,decode_limit=200000;
  bit trace_en=0,en_monitor_ap=1,en_cov=1;
  typedef struct packed {i2c_service_types::smb_op_t op; bit pec;} smb_rule_t;
  smb_rule_t commands[bit [14:0]],direct_reads[bit [6:0]],direct_writes[bit [6:0]];
  int unsigned smb_limit=255;
  time smb_monitor_clock_low_timeout=0;
  time smb_monitor_controller_extension_limit=0,smb_monitor_target_extension_limit=0;
  bit observe_hs_target_stretch=0;
  function bit map_smb(input bit [6:0] addr,input byte unsigned cmd,
                       input i2c_service_types::smb_op_t op,input bit pec);
    import i2c_service_types::*;
    smb_rule_t rule;
    rule='{op,pec};
    if(addr[6:3]==4'hf || (op==HOST_NOTIFY && addr!=8) ||
       (op==ALERT_RESPONSE && addr!=12) ||
       (pec && op inside {QUICK_READ,QUICK_WRITE,HOST_NOTIFY})) return 0;
    case(op)
      RECEIVE_BYTE,QUICK_READ,ALERT_RESPONSE: direct_reads[addr]=rule;
      QUICK_WRITE,HOST_NOTIFY: direct_writes[addr]=rule;
      default: commands[{addr,cmd}]=rule;
    endcase
    return 1;
  endfunction
  virtual function void validate();
    if(smb_limit>255 || $isunknown({smb_monitor_clock_low_timeout,
                                   smb_monitor_controller_extension_limit,smb_monitor_target_extension_limit}) ||
       vif==null || !max_cycles || !(mode inside {UVM_ACTIVE,UVM_PASSIVE}))
      `uvm_fatal("I2C_VIP_CFG","Invalid interface, mode, watchdog or decoder format")
  endfunction
  function new(string name="i2c_cfg"); super.new(name); endfunction
endclass
