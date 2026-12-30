// SPDX-License-Identifier: Apache-2.0
class i2c_responder extends uvm_component;
  `uvm_component_utils(i2c_responder)
  virtual i2c_responder_if vif;
  uvm_analysis_port #(i2c_responder_pkg::packet) observed;
  function new(string name,uvm_component parent);
    super.new(name,parent);
    observed=new("observed",this);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db #(virtual i2c_responder_if)::get(this,"","vif",vif))
      `uvm_fatal("VIF","Missing i2c_responder_if")
  endfunction
  function bit set_smb_command(i2c_service_types::smb_op_t op,byte unsigned cmd,
      bit use_pec,i2c_responder_pkg::packet reply=null);
    return vif.set_smb_command(op,cmd,use_pec,reply);
  endfunction
  task post(i2c_responder_pkg::packet response);
    i2c_responder_pkg::packet snapshot;
    if(response==null) `uvm_fatal("REPLY","Null policy packet")
    snapshot=new response;
    vif.replies.put(snapshot);
  endtask
  function bit reply_to(i2c_responder_pkg::packet request,response);
    return vif.reply_to(request,response);
  endfunction
  task run_phase(uvm_phase phase);
    i2c_responder_pkg::packet p;
    fork
      vif.serve();
      forever begin
        vif.requests.get(p);
        observed.write(p);
      end
    join
  endtask
endclass
