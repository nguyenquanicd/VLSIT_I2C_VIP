class i2c_item extends uvm_sequence_item;
  `uvm_object_utils(i2c_item)
  rand bit [6:0] addr;
  rand bit [7:0] data;
  rand bit read_en;
  logic [31:0] result;
  typedef enum {NO_FAULT,UNKNOWN_ENABLE} injection_e;
   injection_e inj=NO_FAULT;
   string exp_chk_id;
   bit aborted;
  bit extended_mode;
  logic [31:0] words[$], masks[$], responses[$];
  int unsigned status;
  int unsigned opt_addr = 32;
  int unsigned opt_ten_bit = 0;
  int unsigned opt_read_count = 0;
  typedef enum {OK,ERROR,ABORTED_BY_RESET,TIMEOUT} completion_e;
  completion_e completion;
  time started,finished;
  constraint legal_request { addr inside {[8:7'h77]}; }
  virtual function void do_copy(uvm_object rhs);
    i2c_item source;
    if(!$cast(source,rhs) || source==null) begin
      `uvm_fatal("COPY","Unexpected transaction type")
      return;
    end
    super.do_copy(rhs);
    inj=source.inj; exp_chk_id=source.exp_chk_id;
    addr=source.addr;
    data=source.data;
    read_en=source.read_en;
    result=source.result;
    aborted=source.aborted;
    extended_mode=source.extended_mode;
    words=source.words;
    masks=source.masks;
    responses=source.responses;
    status=source.status;
    opt_addr=source.opt_addr;
    opt_ten_bit=source.opt_ten_bit;
    opt_read_count=source.opt_read_count;
    completion=source.completion;
    started=source.started;
    finished=source.finished;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    i2c_item other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(extended_mode!=other.extended_mode) return 0;
    if(extended_mode) begin
      if(words!==other.words) return 0;
      if(masks!==other.masks) return 0;
      if(responses!==other.responses) return 0;
      if(opt_addr!==other.opt_addr) return 0;
      if(opt_ten_bit!==other.opt_ten_bit) return 0;
      if(opt_read_count!==other.opt_read_count) return 0;
    end else begin
      if(addr!==other.addr) return 0;
      if(data!==other.data) return 0;
      if(read_en!==other.read_en) return 0;
      if(result!==other.result) return 0;
    end
    return 1;
  endfunction
  virtual function string convert2string();
    string text; text="i2c_item";
    text={text,$sformatf(" addr=%0h",addr)};
    text={text,$sformatf(" data=%0h",data)};
    text={text,$sformatf(" read_en=%0h",read_en)};
    text={text,$sformatf(" result=%0h",result)};
    text={text,$sformatf(" aborted=%0h",aborted)};
    text={text,$sformatf(" extended_mode=%0h",extended_mode)};
    foreach(words[i]) text={text,$sformatf(" words[%0d]=%0h",i,words[i])};
    foreach(masks[i]) text={text,$sformatf(" masks[%0d]=%0h",i,masks[i])};
    foreach(responses[i]) text={text,$sformatf(" responses[%0d]=%0h",i,responses[i])};
    text={text,$sformatf(" status=%0h",status)};
    text={text,$sformatf(" opt_addr=%0h",opt_addr)};
    text={text,$sformatf(" opt_ten_bit=%0h",opt_ten_bit)};
    text={text,$sformatf(" opt_read_count=%0h",opt_read_count)};
    text={text,$sformatf(" completion=%0h",completion)};
    text={text,$sformatf(" started=%0h",started)};
    text={text,$sformatf(" finished=%0h",finished)};
    return text;
  endfunction
  virtual function void do_record(uvm_recorder recorder);
    super.do_record(recorder);
    recorder.record_field("addr",addr,$bits(addr),UVM_HEX);
    recorder.record_field("data",data,$bits(data),UVM_HEX);
    recorder.record_field("read_en",read_en,$bits(read_en),UVM_HEX);
    recorder.record_field("result",result,$bits(result),UVM_HEX);
    recorder.record_field("aborted",aborted,$bits(aborted),UVM_HEX);
    recorder.record_field("extended_mode",extended_mode,$bits(extended_mode),UVM_HEX);
    foreach(words[i]) recorder.record_field($sformatf("words[%0d]",i),words[i],$bits(words[i]),UVM_HEX);
    foreach(masks[i]) recorder.record_field($sformatf("masks[%0d]",i),masks[i],$bits(masks[i]),UVM_HEX);
    foreach(responses[i]) recorder.record_field($sformatf("responses[%0d]",i),responses[i],$bits(responses[i]),UVM_HEX);
    recorder.record_field("status",status,$bits(status),UVM_HEX);
    recorder.record_field("opt_addr",opt_addr,$bits(opt_addr),UVM_HEX);
    recorder.record_field("opt_ten_bit",opt_ten_bit,$bits(opt_ten_bit),UVM_HEX);
    recorder.record_field("opt_read_count",opt_read_count,$bits(opt_read_count),UVM_HEX);
    recorder.record_field("completion",completion,$bits(completion),UVM_HEX);
    recorder.record_field("started",started,$bits(started),UVM_HEX);
    recorder.record_field("finished",finished,$bits(finished),UVM_HEX);
  endfunction
  function new(string name="i2c_item");
    super.new(name);
    addr=32; data=165;
  endfunction
endclass

class i2c_sample extends uvm_sequence_item;
  `uvm_object_utils(i2c_sample)
  logic scl_low;
  logic sda_low;
  logic scl;
  logic sda;
  time stamp;
  function new(string name="i2c_sample"); super.new(name); endfunction
endclass
