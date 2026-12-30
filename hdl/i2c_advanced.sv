// SPDX-License-Identifier: Apache-2.0

// Lumped bus charge model. Units are ohms, pF and ns.
interface i2c_rc_if(input logic ref_clk,low_request,hs_mode);
  timeunit 1ns; timeprecision 1ps;
  real vdd=3.3,volts=3.3,r_pull=2200.0,r_hs=330.0,r_on=20.0,cap_pf=100.0;
  logic sampled=1;
  realtime prev=0;
  always @(posedge ref_clk) begin
    real tau,target,r,dt;
    dt=$realtime-prev; prev=$realtime;
    r=hs_mode?r_hs:r_pull;
    target=low_request?vdd*r_on/(r+r_on):vdd;
    tau=cap_pf*0.001*(low_request?r*r_on/(r+r_on):r);
    if(tau<=0) $fatal(1,"Invalid I2C line parameters");
    volts=target+(volts-target)*$exp(-dt/tau);
    if(volts<=0.3*vdd) sampled=0;
    else if(volts>=0.7*vdd) sampled=1;
  end
endinterface
