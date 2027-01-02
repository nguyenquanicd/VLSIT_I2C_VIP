// SPDX-License-Identifier: Apache-2.0
// New object per observation. No dependency on the driver or sequence item.
class i2c_transfer extends uvm_sequence_item;
  time started,finished;
  bit aborted_by_reset,malformed;
  longint unsigned start_cycle;
  logic [31:0] words[$];
  logic [9:0] address;
  logic read_en;
  logic [7:0] header;
  logic header_ack;
  logic ninth[$];
  bit restarted;
  bit repeated_end;
  bit ten_bit;
  bit hs_code,hs_mode,start_byte,after_start_byte;
  bit hs_stretch_probe_valid;
  int unsigned hs_stretch_intervals=0,hs_stretch_violations=0;
  bit general_call,device_id_selected;
  bit [6:0] device_id_target;
  bit [2:0] hs_master;
  int unsigned segment;
  string reason;
  function bit get_general_call(output logic [7:0] command,output bit hardware,
      output logic [7:0] payload[$]);
    command='x; hardware=0; payload.delete();
    if(!general_call || aborted_by_reset || malformed || header_ack!==1 ||
       !words.size() || ninth.size()!=words.size() || $isunknown(words[0][7:0])) return 0;
    command=words[0][7:0]; hardware=command[0];
    for(int i=1;i<words.size();i++) payload.push_back(words[i][7:0]);
    return 1;
  endfunction
  function bit get_device_id(output logic [23:0] identification);
    identification='x;
    if(!device_id_selected || !read_en || aborted_by_reset || malformed ||
       header_ack!==1 || words.size()<3 || ninth.size()!=words.size()) return 0;
    foreach(words[i]) begin
      if(ninth[i]!==((i==words.size()-1)?1'b1:1'b0) ||
         $isunknown(words[i][7:0]) || words[i][7:0]!==words[i%3][7:0]) return 0;
    end
    identification={words[0][7:0],words[1][7:0],words[2][7:0]};
    return 1;
  endfunction
  `uvm_object_utils(i2c_transfer)
  virtual function void do_copy(uvm_object rhs);
    i2c_transfer source;
    if(!$cast(source,rhs) || source==null) begin
      `uvm_fatal("COPY","Unexpected transaction type")
      return;
    end
    super.do_copy(rhs);
    started=source.started;
    finished=source.finished;
    aborted_by_reset=source.aborted_by_reset;
    malformed=source.malformed;
    start_cycle=source.start_cycle;
    words=source.words;
    address=source.address;
    read_en=source.read_en;
    header=source.header;
    header_ack=source.header_ack;
    ninth=source.ninth;
    restarted=source.restarted;
    repeated_end=source.repeated_end;
    ten_bit=source.ten_bit;
    hs_code=source.hs_code; hs_mode=source.hs_mode; hs_master=source.hs_master;
    hs_stretch_probe_valid=source.hs_stretch_probe_valid;
    hs_stretch_intervals=source.hs_stretch_intervals; hs_stretch_violations=source.hs_stretch_violations;
    start_byte=source.start_byte; after_start_byte=source.after_start_byte;
    general_call=source.general_call;
    device_id_selected=source.device_id_selected; device_id_target=source.device_id_target;
    segment=source.segment;
    reason=source.reason;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_transfer other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(words!==other.words) return 0;
    if(address!==other.address) return 0;
    if(read_en!==other.read_en) return 0;
    if(header!==other.header) return 0;
    if(header_ack!==other.header_ack) return 0;
    if(ninth!==other.ninth) return 0;
    if(restarted!==other.restarted) return 0;
    if(repeated_end!==other.repeated_end) return 0;
    if(ten_bit!==other.ten_bit || hs_code!=other.hs_code || hs_mode!=other.hs_mode ||
       hs_master!=other.hs_master || start_byte!=other.start_byte ||
       after_start_byte!=other.after_start_byte) return 0;
    if(hs_stretch_probe_valid!=other.hs_stretch_probe_valid || hs_stretch_intervals!=other.hs_stretch_intervals ||
       hs_stretch_violations!=other.hs_stretch_violations) return 0;
    if(general_call!=other.general_call || device_id_selected!=other.device_id_selected ||
       device_id_target!=other.device_id_target || segment!==other.segment) return 0;
    return 1;
  endfunction
  virtual function string convert2string();
    string text; text="i2c_transfer";
    text={text,$sformatf(" started=%0h",started)};
    text={text,$sformatf(" finished=%0h",finished)};
    text={text,$sformatf(" aborted_by_reset=%0h",aborted_by_reset)};
    text={text,$sformatf(" malformed=%0h",malformed)};
    text={text,$sformatf(" start_cycle=%0h",start_cycle)};
    foreach(words[i]) text={text,$sformatf(" words[%0d]=%0h",i,words[i])};
    text={text,$sformatf(" address=%0h",address)};
    text={text,$sformatf(" read_en=%0h",read_en)};
    text={text,$sformatf(" header=%0h",header)};
    text={text,$sformatf(" header_ack=%0h",header_ack)};
    foreach(ninth[i]) text={text,$sformatf(" ninth[%0d]=%0h",i,ninth[i])};
    text={text,$sformatf(" restarted=%0h",restarted)};
    text={text,$sformatf(" repeated_end=%0h",repeated_end)};
    text={text,$sformatf(" ten_bit=%0h",ten_bit)};
    text={text,$sformatf(" segment=%0h",segment)};
    if(start_byte) text={text," START byte"};
    if(after_start_byte) text={text," after START byte"};
    if(general_call) text={text," General Call"};
    if(device_id_selected) text={text,$sformatf(" Device ID target=%02h",device_id_target)};
    text={text," ",reason};
    return text;
  endfunction
  virtual function void do_record(uvm_recorder recorder);
    super.do_record(recorder);
    recorder.record_field("started",started,$bits(started),UVM_HEX);
    recorder.record_field("finished",finished,$bits(finished),UVM_HEX);
    recorder.record_field("aborted_by_reset",aborted_by_reset,$bits(aborted_by_reset),UVM_HEX);
    recorder.record_field("malformed",malformed,$bits(malformed),UVM_HEX);
    recorder.record_field("start_cycle",start_cycle,$bits(start_cycle),UVM_HEX);
    foreach(words[i]) recorder.record_field($sformatf("words[%0d]",i),words[i],$bits(words[i]),UVM_HEX);
    recorder.record_field("address",address,$bits(address),UVM_HEX);
    recorder.record_field("read_en",read_en,$bits(read_en),UVM_HEX);
    recorder.record_field("header",header,$bits(header),UVM_HEX);
    recorder.record_field("header_ack",header_ack,$bits(header_ack),UVM_HEX);
    foreach(ninth[i]) recorder.record_field($sformatf("ninth[%0d]",i),ninth[i],$bits(ninth[i]),UVM_HEX);
    recorder.record_field("restarted",restarted,$bits(restarted),UVM_HEX);
    recorder.record_field("repeated_end",repeated_end,$bits(repeated_end),UVM_HEX);
    recorder.record_field("ten_bit",ten_bit,$bits(ten_bit),UVM_HEX);
    recorder.record_field("hs_code",hs_code,1,UVM_BIN);
    recorder.record_field("hs_mode",hs_mode,1,UVM_BIN);
    recorder.record_field("hs_master",hs_master,3,UVM_DEC);
    recorder.record_field("hs_stretch_probe_valid",hs_stretch_probe_valid,1,UVM_BIN);
    recorder.record_field("hs_stretch_intervals",hs_stretch_intervals,32,UVM_DEC);
    recorder.record_field("hs_stretch_violations",hs_stretch_violations,32,UVM_DEC);
    recorder.record_field("start_byte",start_byte,1,UVM_BIN);
    recorder.record_field("after_start_byte",after_start_byte,1,UVM_BIN);
    recorder.record_field("segment",segment,$bits(segment),UVM_HEX);
    recorder.record_field("general_call",general_call,1,UVM_BIN);
    recorder.record_field("device_id_selected",device_id_selected,1,UVM_BIN);
    recorder.record_field("device_id_target",device_id_target,7,UVM_HEX);
    recorder.record_string("reason",reason);
  endfunction
  function new(string name="i2c_transfer");
    super.new(name); started=$time;
  endfunction
endclass

// One independent observation for a registered SMBus transaction.
class i2c_smb_record extends uvm_object;
  i2c_service_types::smb_op_t op;
  bit [6:0] address;
  logic [7:0] command,expected_pec,observed_pec;
  logic [7:0] outgoing[$],incoming[$];
  bit use_pec,pec_present,pec_error,length_error,ack_error,framing_error;
  time started,finished;
  `uvm_object_utils_begin(i2c_smb_record)
    `uvm_field_enum(i2c_service_types::smb_op_t,op,UVM_DEFAULT)
    `uvm_field_int(address,UVM_DEFAULT)
    `uvm_field_int(command,UVM_DEFAULT)
    `uvm_field_int(expected_pec,UVM_DEFAULT)
    `uvm_field_int(observed_pec,UVM_DEFAULT)
    `uvm_field_int(use_pec,UVM_DEFAULT)
    `uvm_field_int(pec_present,UVM_DEFAULT)
    `uvm_field_int(pec_error,UVM_DEFAULT)
    `uvm_field_int(length_error,UVM_DEFAULT)
    `uvm_field_int(ack_error,UVM_DEFAULT)
    `uvm_field_int(framing_error,UVM_DEFAULT)
    `uvm_field_int(started,UVM_DEFAULT)
    `uvm_field_int(finished,UVM_DEFAULT)
    `uvm_field_queue_int(outgoing,UVM_DEFAULT)
    `uvm_field_queue_int(incoming,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="i2c_smb_record");
    super.new(name);
  endfunction
  function bit ok();
    return !(pec_error || length_error || ack_error || framing_error);
  endfunction
endclass

class i2c_arp_record extends uvm_object;
  typedef enum {PREPARE,RESET_GENERAL,GET_UDID_GENERAL,ASSIGN_ADDRESS,
                RESET_DIRECTED,GET_UDID_DIRECTED,NOTIFY_CONTROLLER,INVALID} operation_t;
  operation_t operation=INVALID;
  logic [7:0] command,expected_pec,observed_pec;
  logic [127:0] udid;
  logic [6:0] device_address,command_address;
  bit device_address_valid,pec_present,pec_error,length_error,ack_error,framing_error;
  time started,finished;
  `uvm_object_utils_begin(i2c_arp_record)
    `uvm_field_enum(operation_t,operation,UVM_DEFAULT)
    `uvm_field_int(command,UVM_DEFAULT)
    `uvm_field_int(expected_pec,UVM_DEFAULT)
    `uvm_field_int(observed_pec,UVM_DEFAULT)
    `uvm_field_int(udid,UVM_DEFAULT)
    `uvm_field_int(device_address,UVM_DEFAULT)
    `uvm_field_int(command_address,UVM_DEFAULT)
    `uvm_field_int(device_address_valid,UVM_DEFAULT)
    `uvm_field_int(pec_present,UVM_DEFAULT)
    `uvm_field_int(pec_error,UVM_DEFAULT)
    `uvm_field_int(length_error,UVM_DEFAULT)
    `uvm_field_int(ack_error,UVM_DEFAULT)
    `uvm_field_int(framing_error,UVM_DEFAULT)
    `uvm_field_int(started,UVM_DEFAULT)
    `uvm_field_int(finished,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="i2c_arp_record");
    super.new(name);
  endfunction
  function bit ok();
    return operation!=INVALID && !(pec_error || length_error || ack_error || framing_error);
  endfunction
endclass

typedef enum {SMB_SCL_TIMEOUT,SMB_SCL_RELEASED,SMB_SCL_UNKNOWN,SMB_RECOVERY_STOP,
              SMB_RECOVERY_START,SMB_RECOVERY_RESET,SMB_RECOVERY_NEW_TIMEOUT} i2c_smb_clock_event_kind;

class i2c_smb_clock_event extends uvm_object;
  i2c_smb_clock_event_kind kind;
  longint unsigned timeout_id;
  realtime low_started,timeout_at,observed_at;
  bit in_segment,header_valid;
  logic [7:0] header;
  `uvm_object_utils_begin(i2c_smb_clock_event)
    `uvm_field_enum(i2c_smb_clock_event_kind,kind,UVM_DEFAULT)
    `uvm_field_int(timeout_id,UVM_DEFAULT)
    `uvm_field_real(low_started,UVM_DEFAULT)
    `uvm_field_real(timeout_at,UVM_DEFAULT)
    `uvm_field_real(observed_at,UVM_DEFAULT)
    `uvm_field_int(in_segment,UVM_DEFAULT)
    `uvm_field_int(header_valid,UVM_DEFAULT)
    `uvm_field_int(header,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="i2c_smb_clock_event"); super.new(name); endfunction
endclass

typedef enum {SMB_EXTENSION_ACK,SMB_EXTENSION_STOP,SMB_EXTENSION_ABORT} i2c_smb_extension_boundary;

class i2c_smb_extension_record extends uvm_object;
  i2c_smb_extension_boundary boundary;
  int unsigned segment,octet;
  realtime started_at,controller_window_started,observed_at,controller_ns,target_ns;
  bit controller_valid,target_valid,controller_over_limit,target_over_limit;
  `uvm_object_utils_begin(i2c_smb_extension_record)
    `uvm_field_enum(i2c_smb_extension_boundary,boundary,UVM_DEFAULT)
    `uvm_field_int(segment,UVM_DEFAULT)
    `uvm_field_int(octet,UVM_DEFAULT)
    `uvm_field_real(started_at,UVM_DEFAULT)
    `uvm_field_real(controller_window_started,UVM_DEFAULT)
    `uvm_field_real(observed_at,UVM_DEFAULT)
    `uvm_field_real(controller_ns,UVM_DEFAULT)
    `uvm_field_real(target_ns,UVM_DEFAULT)
    `uvm_field_int(controller_valid,UVM_DEFAULT)
    `uvm_field_int(target_valid,UVM_DEFAULT)
    `uvm_field_int(controller_over_limit,UVM_DEFAULT)
    `uvm_field_int(target_over_limit,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="i2c_smb_extension_record"); super.new(name); endfunction
endclass

class i2c_hs_stretch_record extends uvm_object;
  realtime started_at,finished_at;
  logic [7:0] header;
  bit [2:0] master_code;
  logic previous_ninth;
  int unsigned segment,octet,bit_slot;
  bit after_ninth,violation,scl_high_during_hold,probe_unknown,interrupted;
  `uvm_object_utils_begin(i2c_hs_stretch_record)
    `uvm_field_real(started_at,UVM_DEFAULT)
    `uvm_field_real(finished_at,UVM_DEFAULT)
    `uvm_field_int(header,UVM_DEFAULT)
    `uvm_field_int(master_code,UVM_DEFAULT)
    `uvm_field_int(previous_ninth,UVM_DEFAULT)
    `uvm_field_int(segment,UVM_DEFAULT)
    `uvm_field_int(octet,UVM_DEFAULT)
    `uvm_field_int(bit_slot,UVM_DEFAULT)
    `uvm_field_int(after_ninth,UVM_DEFAULT)
    `uvm_field_int(violation,UVM_DEFAULT)
    `uvm_field_int(scl_high_during_hold,UVM_DEFAULT)
    `uvm_field_int(probe_unknown,UVM_DEFAULT)
    `uvm_field_int(interrupted,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="i2c_hs_stretch_record"); super.new(name); endfunction
endclass

class i2c_monitor extends uvm_monitor;
  `uvm_component_utils(i2c_monitor)
  i2c_cfg cfg;
  int count,octets,segment;
  uvm_analysis_port #(i2c_smb_record) smb_observed;
  uvm_analysis_port #(i2c_arp_record) arp_observed;
  uvm_analysis_port #(i2c_smb_clock_event) smb_clock_events;
  uvm_analysis_port #(i2c_smb_extension_record) smb_extensions;
  uvm_analysis_port #(i2c_hs_stretch_record) hs_stretches;
  i2c_smb_record pending_smb;
  i2c_arp_record pending_arp;
  i2c_smb_clock_event smb_clock_context;
  bit scl_low_tracking,hold_expired;
  realtime scl_low_started;
  longint unsigned smb_clock_timeout_id=0,segment_low_samples=0;
  bit extension_active,controller_extension_valid,target_extension_valid;
  realtime extension_started_at,controller_window_started,previous_extension_sample,controller_extra_ns,target_extra_ns;
  logic previous_controller_extra,previous_target_extra;
  i2c_hs_stretch_record pending_hs_stretch;
  logic last_hs_ninth;

  function automatic logic [7:0] pec_byte(logic [7:0] remainder,v);
    for(int i=7;i>=0;i--) begin
      logic feedback;
      feedback=remainder[7]^v[i];
      remainder={remainder[6:0],1'b0} ^ ({8{feedback}} & 8'h07);
    end
    return remainder;
  endfunction

  function automatic void decode_arp_segment(input i2c_transfer f,
      input i2c_arp_record r,input int payload_count,input bit final_segment,input bit use_pec=1);
    int expected_count;
    expected_count=payload_count+int'(final_segment && use_pec);
    r.finished=f.finished;
    r.framing_error|=f.malformed || f.aborted_by_reset || f.repeated_end==final_segment;
    r.ack_error|=f.header_ack!==1;
    r.length_error|=f.words.size()!=expected_count || f.ninth.size()!=f.words.size();
    r.expected_pec=pec_byte(r.expected_pec,f.header);
    foreach(f.words[i]) begin
      if(i<f.ninth.size() && f.ninth[i]!== (f.read_en && i==expected_count-1)) r.ack_error=1;
      if(i<payload_count) r.expected_pec=pec_byte(r.expected_pec,f.words[i][7:0]);
      else if(use_pec && final_segment && i==payload_count) begin
        r.pec_present=1;
        r.observed_pec=f.words[i][7:0];
      end
    end
    if(use_pec && final_segment) r.pec_error=!r.pec_present ||
      $isunknown({r.observed_pec,r.expected_pec}) || r.observed_pec!==r.expected_pec;
  endfunction

  function automatic void decode_arp_identity(input i2c_transfer f,
      input i2c_arp_record r,input int count_index);
    logic [7:0] encoded_address;
    if(f.words.size()<count_index+18) return;
    if(f.words[count_index][7:0]!==8'd17) r.length_error=1;
    for(int i=0;i<16;i++) r.udid[127-8*i-:8]=f.words[count_index+1+i][7:0];
    encoded_address=f.words[count_index+17][7:0];
    if($isunknown(encoded_address) ||
       (r.operation!=i2c_arp_record::ASSIGN_ADDRESS && encoded_address[0]!==1) ||
       (r.operation==i2c_arp_record::ASSIGN_ADDRESS && encoded_address[7:1]==7'h7f) ||
       (r.operation==i2c_arp_record::GET_UDID_DIRECTED &&
        encoded_address[7:1]!==r.command_address)) r.framing_error=1;
    else if(encoded_address!=8'hff) begin
      r.device_address=encoded_address[7:1];
      r.device_address_valid=1;
    end
  endfunction

  function void decode_arp(i2c_transfer f);
    i2c_arp_record r;
    bit address_frame;
    address_frame=!f.ten_bit && !f.hs_mode && f.header inside {8'hc2,8'hc3};
    if(pending_arp!=null) begin
      r=pending_arp;
      pending_arp=null;
      if(address_frame && f.header===8'hc3 && f.restarted) begin
        decode_arp_segment(f,r,18,1);
        decode_arp_identity(f,r,0);
        arp_observed.write(r);
        return;
      end
      r.framing_error=1; r.pec_error=1;
      arp_observed.write(r);
    end
    if(!f.ten_bit && !f.hs_mode && f.header===8'h10 && f.words.size()>=3 &&
       f.words[1][7:0]===0 && f.words[2][7:0]===0) begin
      r=new();
      r.operation=i2c_arp_record::NOTIFY_CONTROLLER;
      r.started=f.started;
      r.expected_pec=0;
      if($isunknown(f.words[0][7:0]) || f.words[0][0]!==0 ||
         !(f.words[0][7:1] inside {[7'h08:7'h77]})) r.framing_error=1;
      else begin
        r.command_address=f.words[0][7:1];
        r.device_address=r.command_address;
        r.device_address_valid=1;
      end
      decode_arp_segment(f,r,3,1,0);
      arp_observed.write(r);
      return;
    end
    if(!address_frame || f.header!==8'hc2 || !f.words.size()) return;
    r=new();
    r.started=f.started;
    r.command=f.words[0][7:0];
    r.expected_pec=0;
    case(r.command)
      8'h01: r.operation=i2c_arp_record::PREPARE;
      8'h02: r.operation=i2c_arp_record::RESET_GENERAL;
      8'h03: r.operation=i2c_arp_record::GET_UDID_GENERAL;
      8'h04: r.operation=i2c_arp_record::ASSIGN_ADDRESS;
      default: if(!$isunknown(r.command) && r.command inside {[8'h20:8'hfd]}) begin
        r.command_address=r.command[7:1];
        r.operation=r.command[0]?i2c_arp_record::GET_UDID_DIRECTED:i2c_arp_record::RESET_DIRECTED;
      end
    endcase
    if(r.operation inside {i2c_arp_record::GET_UDID_GENERAL,i2c_arp_record::GET_UDID_DIRECTED}) begin
      decode_arp_segment(f,r,1,0);
      if(!r.framing_error && !r.length_error && !r.ack_error) begin pending_arp=r; return; end
      r.pec_error=1;
    end else if(r.operation==i2c_arp_record::ASSIGN_ADDRESS) begin
      decode_arp_segment(f,r,19,1);
      decode_arp_identity(f,r,1);
    end else decode_arp_segment(f,r,1,1);
    arp_observed.write(r);
  endfunction

  function void decode_smb(i2c_transfer f);
    import i2c_service_types::*;
    i2c_cfg::smb_rule_t rule;
    i2c_smb_record r;
    bit [6:0] addr;
    bit [14:0] key;
    bit combined,block_data,final_part,direct;
    int first,n;
    addr=f.address[6:0]; direct=0; r=null;
    if(pending_smb!=null) begin
      r=pending_smb; pending_smb=null;
      if(!octets || !f.restarted || f.ten_bit || f.address!==r.address || f.read_en!==1) begin
        r.framing_error=1; r.pec_error=r.use_pec;
        smb_observed.write(r); r=null;
      end
    end
    if(f.ten_bit || $isunknown(f.header) || !octets) return;
    if(r==null) begin
      if(f.read_en) begin
        if(!cfg.direct_reads.exists(addr)) return;
        rule=cfg.direct_reads[addr]; direct=1;
      end else if(cfg.direct_writes.exists(addr) &&
          (cfg.direct_writes[addr].op==HOST_NOTIFY || !f.words.size())) begin
        rule=cfg.direct_writes[addr]; direct=1;
      end else begin
        if(!f.words.size() || $isunknown(f.words[0][7:0])) return;
        key={addr,f.words[0][7:0]};
        if(!cfg.commands.exists(key)) return;
        rule=cfg.commands[key];
      end
      r=new(); r.address=addr; r.op=rule.op; r.use_pec=rule.pec;
      r.expected_pec=0; r.started=f.started;
      if(!direct) r.command=f.words[0][7:0];
    end
    r.finished=f.finished;
    r.framing_error|=f.malformed || f.aborted_by_reset;
    r.ack_error|=f.header_ack!==1;
    combined=r.op inside {READ_BYTE,READ_WORD,READ_32,READ_64,BLOCK_READ,
                          PROCESS_CALL,BLOCK_PROCESS_CALL};
    final_part=f.read_en || !combined;
    first=(f.read_en || direct)?0:1;
    block_data=r.op==BLOCK_PROCESS_CALL || (f.read_en?r.op==BLOCK_READ:r.op==BLOCK_WRITE);
    n=0;
    if(block_data) begin
      if(first>=f.words.size() || $isunknown(f.words[first][7:0])) r.length_error=1;
      else n=f.words[first][7:0];
      first++;
      if(n>cfg.smb_limit || (f.read_en && n+r.outgoing.size()>cfg.smb_limit))
        r.length_error=1;
    end else if(f.read_en) case(r.op)
      RECEIVE_BYTE,ALERT_RESPONSE,READ_BYTE:n=1;
      PROCESS_CALL,READ_WORD:n=2;
      READ_32:n=4;
      READ_64:n=8;
      default:n=0;
    endcase else case(r.op)
      WRITE_BYTE:n=1;
      WRITE_WORD,PROCESS_CALL:n=2;
      WRITE_32:n=4;
      WRITE_64:n=8;
      HOST_NOTIFY:n=3;
      default:n=0;
    endcase
    if(f.words.size()!=first+n+(final_part && r.use_pec)) r.length_error=1;
    r.expected_pec=pec_byte(r.expected_pec,f.header);
    foreach(f.words[i]) begin
      if(f.ninth[i]!== (f.read_en && i==f.words.size()-1)) r.ack_error=1;
      if(i<first+n) begin
        r.expected_pec=pec_byte(r.expected_pec,f.words[i][7:0]);
        if(i>=first) begin
          if(f.read_en) r.incoming.push_back(f.words[i][7:0]);
          else r.outgoing.push_back(f.words[i][7:0]);
        end
      end else if(i==first+n && final_part && r.use_pec) begin
        r.pec_present=1; r.observed_pec=f.words[i][7:0];
        r.pec_error=$isunknown({r.observed_pec,r.expected_pec}) || r.observed_pec!==r.expected_pec;
      end
    end
    if(!final_part && f.repeated_end && !r.framing_error) begin
      pending_smb=r; return;
    end
    if(!final_part || f.repeated_end) r.framing_error=1;
    if(r.use_pec && !r.pec_present) r.pec_error=1;
    smb_observed.write(r);
  endfunction
  uvm_analysis_port #(i2c_sample) samples;
  typedef i2c_transfer transfer_t;
  uvm_analysis_port #(transfer_t) transfers,internal_ap;
  uvm_analysis_port #(int unsigned) outstanding_ap;
  bit in_reset=1;
  int unsigned outstanding;
  longint unsigned cycle_count;
  protected transfer_t active_items[$];
  protected uvm_phase current_phase;
  function transfer_t begin_transfer(string label);
    transfer_t item;
    item=transfer_t::type_id::create(label);
    item.start_cycle=cycle_count;
    if(!outstanding) current_phase.raise_objection(this,"receiving");
    active_items.push_back(item);
    outstanding=active_items.size(); outstanding_ap.write(outstanding);
    return item;
  endfunction
  virtual function void post_observe(transfer_t item);
  endfunction
  function void publish(transfer_t item);
    int index;
    index=-1;
    foreach(active_items[j]) if(active_items[j]==item) begin index=j; break; end
    if(index<0) return;
    active_items.delete(index);
    item.finished=$time; outstanding=active_items.size();
    if(item.aborted_by_reset) item.reason="reset";
    else if(item.malformed && !item.reason.len()) item.reason="framing";
    if(cfg.en_monitor_ap && !item.hs_code && !item.hs_mode && !item.start_byte &&
       !(item.header inside {8'h00,8'hf8,8'hf9})) decode_smb(item);
    if(cfg.en_monitor_ap) decode_arp(item);
    internal_ap.write(item);
    post_observe(item);
    if(cfg.trace_en) `uvm_info("OBSERVED",item.convert2string(),UVM_MEDIUM)
    if(cfg.en_monitor_ap) transfers.write(item);
    outstanding_ap.write(outstanding);
    if(!outstanding) current_phase.drop_objection(this,"received");
  endfunction
  function void terminate_partial(bit reset,string reason="framing",bit report_smb_abort=0);
    finish_hs_stretch(1);
    report_smb_extension(SMB_EXTENSION_ABORT);
    while(active_items.size()) begin
      transfer_t partial;
      partial=active_items[0]; partial.aborted_by_reset=reset; partial.malformed=!reset; partial.reason=reason;
      publish(partial);
    end
    if(report_smb_abort && pending_smb!=null) begin
      pending_smb.finished=$time;
      pending_smb.framing_error=1; pending_smb.pec_error=pending_smb.use_pec;
      if(cfg.en_monitor_ap) smb_observed.write(pending_smb);
    end
    flush_decoder();
  endfunction
  function new(string name,uvm_component parent);
    super.new(name,parent); smb_observed=new("smb_observed",this);
    arp_observed=new("arp_observed",this);
    smb_clock_events=new("smb_clock_events",this);
    smb_extensions=new("smb_extensions",this);
    hs_stretches=new("hs_stretches",this);
    transfers=new("transfers",this);
    internal_ap=new("internal_ap",this);
    outstanding_ap=new("outstanding_ap",this); samples=new("samples",this);
  endfunction
  task run_phase(uvm_phase phase);
    i2c_sample pkt;
    current_phase=phase;
    if(cfg.drain_time_ns) phase.phase_done.set_drain_time(this,cfg.drain_time_ns*1ns);
    flush_decoder();
    forever begin
      @(cfg.vif.mon);
      cycle_count++;
      if(cfg.vif.mon.rst_n!==1) begin
        if(!in_reset) begin
          report_smb_clock(SMB_RECOVERY_RESET,1);
          scl_low_tracking=0; hold_expired=0;
          terminate_partial(1);
        end
        in_reset=1; continue;
      end
      in_reset=0;
      pkt=i2c_sample::type_id::create("pkt");
      pkt.stamp=$time;
      pkt.scl_low=cfg.vif.mon.scl_low;
      pkt.sda_low=cfg.vif.mon.sda_low;
      pkt.scl=cfg.vif.mon.scl;
      pkt.sda=cfg.vif.mon.sda;
      if(cfg.smb_monitor_controller_extension_limit || cfg.smb_monitor_target_extension_limit)
        observe_smb_extension(cfg.vif.mon.smb_monitor_controller_extra_low,
                              cfg.vif.mon.smb_monitor_target_stretch_low);
      if(cfg.observe_hs_target_stretch)
        observe_hs_stretch(pkt.scl,cfg.vif.mon.smb_monitor_target_stretch_low);
      if(cfg.smb_monitor_clock_low_timeout) observe_smb_clock(pkt.scl);
      if(cfg.decode_limit && active_items.size() &&
         cycle_count-active_items[0].start_cycle-segment_low_samples>=cfg.decode_limit)
        terminate_partial(0,"timeout");
      if(hold_expired) begin last_scl=pkt.scl; last_sda=pkt.sda; end
      else decode_step(pkt);
      samples.write(pkt);
    end
  endtask

  function void finish_hs_stretch(input bit interrupted=0);
    i2c_hs_stretch_record observation;
    if(pending_hs_stretch==null) return;
    observation=pending_hs_stretch;
    pending_hs_stretch=null;
    observation.finished_at=$realtime;
    observation.interrupted=interrupted;
    if(frame!=null) begin
      frame.hs_stretch_intervals++;
      if(observation.violation) begin
        frame.hs_stretch_violations++;
        frame.malformed=1;
        if(!frame.reason.len()) frame.reason="High-speed target stretched SCL outside the post-ACK clock LOW interval";
      end
    end
    if(cfg.en_monitor_ap) hs_stretches.write(observation);
  endfunction

  function void observe_hs_stretch(input logic scl,target_low);
    if(frame==null || !frame.hs_mode) return;
    if($isunknown(target_low)) begin
      frame.hs_stretch_probe_valid=0;
      if(pending_hs_stretch!=null) begin
        pending_hs_stretch.probe_unknown=1;
        finish_hs_stretch(1);
      end
      return;
    end
    if(target_low===0) begin finish_hs_stretch(); return; end
    if(pending_hs_stretch==null) begin
      pending_hs_stretch=i2c_hs_stretch_record::type_id::create("hs_stretch");
      pending_hs_stretch.started_at=$realtime;
      pending_hs_stretch.master_code=frame.hs_master;
      pending_hs_stretch.header=octets?frame.header:'x;
      pending_hs_stretch.segment=segment;
      pending_hs_stretch.octet=octets;
      pending_hs_stretch.bit_slot=count+1;
      pending_hs_stretch.after_ninth=count==0 && octets>0;
      pending_hs_stretch.previous_ninth=last_hs_ninth;
      pending_hs_stretch.violation=!pending_hs_stretch.after_ninth;
    end
    if(scl===1) begin
      pending_hs_stretch.scl_high_during_hold=1;
      pending_hs_stretch.violation=1;
    end else if($isunknown(scl)) begin
      pending_hs_stretch.probe_unknown=1;
      frame.hs_stretch_probe_valid=0;
    end
  endfunction

  function void observe_smb_extension(input logic controller_extra,target_extra);
    realtime elapsed;
    elapsed=$realtime-previous_extension_sample;
    if(extension_active && last_scl===0) begin
      if(previous_controller_extra===1) controller_extra_ns+=elapsed;
      if(previous_target_extra===1) target_extra_ns+=elapsed;
      if($isunknown(previous_controller_extra)) controller_extension_valid=0;
      if($isunknown(previous_target_extra)) target_extension_valid=0;
    end
    previous_extension_sample=$realtime;
    previous_controller_extra=controller_extra; previous_target_extra=target_extra;
  endfunction

  function void report_smb_extension(input i2c_smb_extension_boundary boundary);
    i2c_smb_extension_record observation;
    if(!extension_active) return;
    if(cfg.en_monitor_ap) begin
      observation=i2c_smb_extension_record::type_id::create("smb_extension");
      observation.boundary=boundary;
      observation.segment=segment;
      observation.octet=octets;
      observation.started_at=extension_started_at;
      observation.controller_window_started=controller_window_started;
      observation.observed_at=$realtime;
      observation.controller_ns=controller_extra_ns;
      observation.target_ns=target_extra_ns;
      observation.controller_valid=controller_extension_valid && cfg.smb_monitor_controller_extension_limit!=0;
      observation.target_valid=target_extension_valid && cfg.smb_monitor_target_extension_limit!=0;
      observation.controller_over_limit=observation.controller_valid &&
        controller_extra_ns>cfg.smb_monitor_controller_extension_limit;
      observation.target_over_limit=observation.target_valid && target_extra_ns>cfg.smb_monitor_target_extension_limit;
      smb_extensions.write(observation);
    end
    controller_extra_ns=0; controller_extension_valid=1; controller_window_started=$realtime;
    if(boundary!=SMB_EXTENSION_ACK) extension_active=0;
  endfunction

  function void report_smb_clock(input i2c_smb_clock_event_kind kind,input bit close_event=0);
    i2c_smb_clock_event observation;
    if(smb_clock_context==null) return;
    if(cfg.en_monitor_ap) begin
      observation=i2c_smb_clock_event::type_id::create("smb_clock");
      observation.copy(smb_clock_context);
      observation.kind=kind; observation.observed_at=$realtime;
      smb_clock_events.write(observation);
    end
    if(close_event) smb_clock_context=null;
  endfunction

  function void observe_smb_clock(input logic scl);
    if(scl===0) begin
      if(frame!=null) segment_low_samples++;
      if(!scl_low_tracking) begin scl_low_tracking=1; scl_low_started=$realtime; end
      if(!hold_expired && $realtime-scl_low_started>=cfg.smb_monitor_clock_low_timeout) begin
        report_smb_clock(SMB_RECOVERY_NEW_TIMEOUT,1);
        smb_clock_context=i2c_smb_clock_event::type_id::create("smb_clock_context");
        smb_clock_context.timeout_id=++smb_clock_timeout_id;
        smb_clock_context.low_started=scl_low_started;
        smb_clock_context.timeout_at=$realtime;
        smb_clock_context.in_segment=frame!=null;
        smb_clock_context.header_valid=frame!=null && octets>0 && !$isunknown(frame.header);
        smb_clock_context.header=smb_clock_context.header_valid?frame.header:'x;
        hold_expired=1;
        terminate_partial(0,"SMBus clock-low timeout",1);
        report_smb_clock(SMB_SCL_TIMEOUT);
      end
    end else begin
      scl_low_tracking=0;
      if(hold_expired) begin
        hold_expired=0;
        report_smb_clock(scl===1?SMB_SCL_RELEASED:SMB_SCL_UNKNOWN,scl!==1);
      end
    end
  endfunction

  transfer_t frame;
  logic last_scl,last_sda;
  logic [7:0] shift;
  logic [9:0] prior_address;
  bit prior_ten,hs_active,prior_device_id,start_byte_active;
  bit [6:0] prior_device_target;
  bit [2:0] active_master;
  function void flush_decoder();
    pending_smb=null;
    if(pending_arp!=null) begin
      pending_arp.framing_error=1; pending_arp.pec_error=1;
      arp_observed.write(pending_arp); pending_arp=null;
    end
    hs_active=0; active_master=0;
    last_hs_ninth='x;
    prior_device_id=0; prior_device_target=0; start_byte_active=0;
    frame=null; last_scl=1; last_sda=1; prior_ten=0; segment=0;
    segment_low_samples=0;
    extension_active=0;
  endfunction

  function void decode_step(i2c_sample p);

    bit start_seen,stop_seen,rise;
    logic value;
    value=p.sda;
    rise=last_scl===0 && p.scl===1;
    start_seen=last_scl===1 && p.scl===1 && last_sda===1 && value===0;
    stop_seen=last_scl===1 && p.scl===1 && last_sda===0 && value===1;
    last_scl=p.scl; last_sda=value;
    if(start_seen || stop_seen) begin
      finish_hs_stretch(1);
      report_smb_clock(stop_seen?SMB_RECOVERY_STOP:SMB_RECOVERY_START,1);
      if(stop_seen) report_smb_extension(SMB_EXTENSION_STOP);
      if(frame!=null) begin
        frame.repeated_end=start_seen;
        frame.malformed|=!octets || count>1 ||
          (frame.ten_bit && !frame.read_en && frame.header_ack && octets<2);
        if(frame.start_byte) begin
          if(frame.segment!=0 || frame.header_ack!==0 || octets!=1 || !start_seen) begin
            frame.malformed=1; frame.reason="Invalid START byte preamble";
          end
          start_byte_active=!frame.malformed;
        end
        if(frame.hs_code) begin
          if(frame.header_ack!==0 || octets!=1) begin
            frame.malformed=1; frame.reason="Invalid High-speed master code segment";
          end
          hs_active=start_seen && !frame.malformed;
          if(hs_active) active_master=frame.hs_master;
        end
        prior_device_id=start_seen && !frame.malformed && frame.header===8'hf8 &&
                        frame.header_ack===1 && frame.words.size()==1 &&
                        frame.ninth.size()==1 && frame.ninth[0]===0 &&
                        !$isunknown(frame.words[0][7:1]);
        if(prior_device_id) begin
          prior_device_target=frame.words[0][7:1];
          frame.device_id_selected=1; frame.device_id_target=prior_device_target;
        end
        prior_address=frame.address;
        prior_ten=frame.ten_bit && frame.header_ack && !frame.malformed;
        publish(frame); frame=null; segment++;
      end
      if(stop_seen) begin
        prior_ten=0; prior_device_id=0; segment=0; hs_active=0; active_master=0;
        start_byte_active=0; return;
      end
      if(!extension_active && (cfg.smb_monitor_controller_extension_limit || cfg.smb_monitor_target_extension_limit)) begin
        extension_active=1; extension_started_at=$realtime; controller_window_started=$realtime;
        controller_extra_ns=0; target_extra_ns=0;
        controller_extension_valid=1; target_extension_valid=1;
      end
      frame=begin_transfer("segment"); frame.segment=segment;
      segment_low_samples=0;
      frame.hs_mode=hs_active; frame.hs_master=active_master;
      frame.hs_stretch_probe_valid=cfg.observe_hs_target_stretch && hs_active;
      last_hs_ninth='x;
      frame.restarted=segment!=0; frame.after_start_byte=start_byte_active;
      count=0; octets=0; shift=0; return;
    end
    if(frame==null || !rise) return;
    if($isunknown(value)) begin frame.malformed=1; frame.reason="unknown SDA sample"; end
    if(count<8) begin shift[7-count]=value; count++; return; end
    if(!octets) begin
      frame.header=shift; frame.read_en=shift[0]; frame.header_ack=!value;
      frame.address=shift[7:1];
      frame.general_call=shift===8'h00; frame.start_byte=shift===8'h01;
      if(shift===8'hf9 && prior_device_id) begin
        frame.device_id_selected=1;
        frame.device_id_target=prior_device_target;
      end
      if((!segment || (segment==1 && start_byte_active)) &&
         shift[7:3]===5'b00001 && !$isunknown(shift[2:0])) begin
        frame.hs_code=1; frame.hs_master=shift[2:0];
      end
      frame.ten_bit=1 && shift[7:3]==5'b11110;
      if(frame.ten_bit && shift[0]) begin
        if(prior_ten && shift[2:1]===prior_address[9:8]) frame.address=prior_address;
        else begin frame.malformed=1; frame.reason="missing ten-bit address prefix"; end
      end
    end else if(octets==1 && frame.ten_bit && !frame.read_en) begin
      frame.address={frame.header[2:1],shift}; frame.header_ack&=!value;
    end else begin
      frame.words.push_back(shift); frame.ninth.push_back(value);
    end
    last_hs_ninth=value;
    octets++; count=0;
    report_smb_extension(SMB_EXTENSION_ACK);
  endfunction
endclass
