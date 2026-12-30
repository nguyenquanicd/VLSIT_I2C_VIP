class i2c_monitor extends uvm_monitor;
  `uvm_component_utils(i2c_monitor)
  i2c_cfg cfg;
  uvm_analysis_port #(i2c_sample) samples;
  function new(string name,uvm_component parent);
    super.new(name,parent); samples=new("samples",this);
  endfunction
  task run_phase(uvm_phase phase);
    i2c_sample pkt;
    forever begin
      @(cfg.vif.mon);
      if(cfg.vif.mon.rst_n!==1) continue;
      pkt=i2c_sample::type_id::create("pkt");
      pkt.stamp=$time;
      pkt.scl_low=cfg.vif.mon.scl_low;
      pkt.sda_low=cfg.vif.mon.sda_low;
      pkt.scl=cfg.vif.mon.scl;
      pkt.sda=cfg.vif.mon.sda;
      samples.write(pkt);
    end
  endtask
endclass
