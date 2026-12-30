// SPDX-License-Identifier: Apache-2.0
task automatic put_checked(input bit [7:0] value,output int unsigned err);
  logic q;
  err=0;
  for(int i=7;i>=0;i--) begin
    sda_low=!value[i]; tick(); scl_low=0; wait_high();
    if(value[i] && sda!==1) begin err=3; return; end
    scl_low=1; tick();
  end
  cycle_bit(1,q);
  if(q!==0) err=2;
endtask

task automatic transfer_block(
  input int unsigned addr, ten_bit, read_count,
  inout logic [31:0] words[$],
  input logic [31:0] masks[$],
  output logic [31:0] responses[$],
  output int unsigned status
);
  status=0; responses.delete();
  begin : execute_block
  logic ack;
  int n;
  n=words.size();
  if(addr>(ten_bit?1023:127) || read_count>n) begin status=1; return; end
  sda_low=0; scl_low=0; wait_high();
  if(sda!==1) begin status=3; return; end
  sda_low=1; tick(); scl_low=1;
  if(ten_bit) begin
    put_checked({5'b11110,addr[9:8],1'b0},status);
    if(!status) put_checked(addr[7:0],status);
  end else put_checked({addr[6:0],read_count>0 && read_count==n},status);
  for(int i=0;i<n-read_count && !status;i++) put_checked(words[i][7:0],status);
  if(!status && read_count && (ten_bit || n>read_count)) begin
    sda_low=0; tick(); scl_low=0; wait_high();
    if(sda!==1) status=3;
    else begin
      sda_low=1; tick(); scl_low=1;
      if(ten_bit) put_checked({5'b11110,addr[9:8],1'b1},status);
      else put_checked({addr[6:0],1'b1},status);
    end
  end
  for(int j=n-read_count;j<n && !status;j++) begin
    words[j]=0;
    for(int k=7;k>=0;k--) cycle_bit(1,words[j][k]);
    cycle_bit(j==n-1,ack);
  end
  if(status!=3) begin sda_low=1; tick(); scl_low=0; wait_high(); end
  sda_low=0; scl_low=0; tick();
  end
endtask


task automatic clear_bus(output bit released);
  sda_low=0; scl_low=0; wait_high();
  repeat(9) begin
    if(sda===1) break;
    scl_low=1; tick(); scl_low=0; wait_high();
  end
  scl_low=1; tick(); sda_low=1; tick(); scl_low=0; wait_high();
  sda_low=0; tick(); released=sda===1;
endtask
task automatic hs_prefix(input bit [2:0] master_id,output int unsigned status);
  sda_low=0; scl_low=0; wait_high();
  if(sda!==1) begin status=3; return; end
  sda_low=1; tick(); scl_low=1;
  put_checked({5'b00001,master_id},status);
  if(status==2) status=0; else if(!status) status=2;
  sda_low=0; tick(); scl_low=0; wait_high();
endtask
