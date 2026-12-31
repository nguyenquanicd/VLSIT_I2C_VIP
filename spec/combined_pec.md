# PEC across combined I2C segments

Set p_use_pec on i2c_combined_transfer_seq or pass use_pec as the final combined_transfer argument. PEC mode requires one 7-bit address shared by all segments and at least one byte of data per segment. Supply any command and count octets explicitly in lengths and outgoing. Read lengths are fixed by the caller. For target-selected SMBus block lengths use the existing smbus command.

The controller initializes CRC-8 to zero, includes each address header with its direction and processes all payload bytes in wire order. Repeated START keeps the existing CRC. Intermediate read segments end in NACK as before. On the final read the controller ACKs the final data byte, receives the PEC byte and NACKs it. On a final write the controller appends the PEC byte and checks the target ACK.

PEC is excluded from incoming and counts. If the final read PEC mismatches, status is 7, the controller attempts STOP and the final segment is excluded from completed. Treat its returned payload as unverified. A rejected write PEC follows the normal NACK path. The existing deadline includes the additional byte, STOP and clock stretching.

The example sends a command and a two-byte word, then reads a two-byte response. Configure a compatible SMBus process-call responder with PEC and register the passive command layout if decoding SMBus semantics.

~~~systemverilog
  import i2c_vip_pkg::*;
  task automatic example(i2c_agent agent);
    i2c_combined_transfer_seq seq=new();
    seq.command.p_addresses='{7'h50,7'h50};
    seq.command.p_ten='{0,0};
    seq.command.p_reads='{0,1};
    seq.command.p_lengths='{3,2};
    seq.command.p_outgoing='{8'h22,8'h34,8'h12};
    seq.command.p_budget=2000;
    seq.command.p_use_pec=1;
    seq.start(agent.sequencer);
  endtask
~~~


Runtime qualification remains NOT_RUN.

## Combined retry with PEC

See [Retain PEC through retries of combined I2C segment lists](retry_pec.md). Runtime qualification remains NOT_RUN.
