# High-speed pointer and page access

Set `p_hs_master` and the prefix and High-speed tick multipliers on `i2c_pointer_transfer_seq`. The defaults retain ordinary pointer transfers. Direct callers can pass the timing options after status. Use a target and harness that support this signaling mode.

A pointer read shares one High-speed master-code prefix across pointer selection and the repeated START read. A page write sends a fresh prefix after every previous STOP. Both seven-bit and ten-bit address paths use their existing address selection rules. Little-endian or big-endian pointer bytes, page splitting, capacity checks and partial results use the same pointer API.

ACK polls use the selected High-speed mode by default. Set `p_poll_high_speed=0` to issue the address-only probes at the ordinary cadence while keeping access transfers in High-speed mode. Each High-speed poll sends a fresh master code. An unexpected prefix ACK ends the command with status 8. Only an address NACK during polling permits another probe. An unsuccessful operation leaves its existing partial results and never replays payload.

The shared reference-cycle budget includes prefixes, clock stretching, STOP, acquisition and all poll gaps. The example writes across a page boundary and polls readiness separately for each completed page.


~~~systemverilog

  import i2c_vip_pkg::*;
  task automatic example(i2c_agent agent);
    i2c_pointer_transfer_seq seq=new();
    seq.command.p_target=10'h2a5;
    seq.command.p_ten_bit=1;
    seq.command.p_offset=62;
    seq.command.p_pointer_bytes=2;
    seq.command.p_capacity=2048;
    seq.command.p_page_bytes=64;
    seq.command.p_length=4;
    seq.command.p_payload='{8'h12,8'h34,8'h56,8'h78};
    seq.command.p_hs_master=3;
    seq.command.p_prefix_ticks=8;
    seq.command.p_hs_ticks=1;
    seq.command.p_poll_limit=4;
    seq.command.p_poll_gap=16;
    seq.command.p_budget=10000;
    seq.start(agent.sequencer);
  endtask

~~~


Runtime qualification remains NOT_RUN.
