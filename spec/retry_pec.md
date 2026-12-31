# Combined retry with PEC

Set `p_use_pec` on `i2c_retry_combined_seq.command` to apply the existing combined PEC rules to every attempt. Direct `retry_combined` calls accept the same flag after the High-speed timing arguments. PEC uses one seven-bit address across all segments, fixed positive lengths and the normal speed path.

Each attempt initializes its own CRC before sending any address or payload. Only an arbitration loss or an enabled address NACK can permit another attempt. The default replay guard stops retries once the first address has been accepted. Set replay explicitly only for an operation that can safely repeat after target side effects. A read PEC mismatch is terminal with status 7. A rejected write PEC remains a data-phase NACK.

The shared deadline includes backoff, clock stretching and each PEC octet. Attempt history remains indexed in attempt order. The final payload and segment outputs follow the existing last-attempt semantics. Use the dedicated SMBus service for target-selected block lengths.


~~~systemverilog

  import i2c_vip_pkg::*;
  task automatic example(i2c_agent agent);
    i2c_retry_combined_seq seq=new();
    seq.command.p_addresses='{7'h50,7'h50};
    seq.command.p_ten='{0,0};
    seq.command.p_reads='{0,1};
    seq.command.p_lengths='{3,2};
    seq.command.p_outgoing='{8'h22,8'h34,8'h12};
    seq.command.p_budget=6000;
    seq.command.p_backoff='{8,16};
    seq.command.p_retry_address_nack=1;
    seq.command.p_use_pec=1;
    seq.start(agent.sequencer);
  endtask

~~~


Runtime qualification remains NOT_RUN.
