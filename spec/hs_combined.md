# High-speed combined transfers

Use i2c_combined_transfer_seq with p_hs_master in the range 0 through 7. The default -1 selects the original operation. For direct combined_transfer calls, the optional master index and the prefix and High-speed tick multipliers follow use_pec. PEC and this High-speed profile cannot be combined in one call.

After acquiring an idle bus, the controller sends START and the High-speed master code at prefix_ticks reference clocks per timing step. A released ninth bit is required. An unexpected ACK ends the command with status 8 and STOP. Arbitration loss releases the bus without STOP. On a valid NACK the controller changes to hs_ticks while SCL is low and issues repeated START. Subsequent seven- or ten-bit address segments use that cadence through STOP. Both multipliers must be positive and the prefix multiplier must be at least the High-speed multiplier.

The deadline remains measured in reference cycles and applies to both cadences and any clock stretching. The digital interface uses open-drain pins. Select the reference clock and multipliers for the link and provide appropriate pull-ups. The analog Hs-mode current-source behavior and electrical timing need a separate harness model. See [NXP UM10204 High-speed mode](https://assets.nexperia.com/documents/user-manual/UM10204.pdf#page=39).

The passive monitor marks the initial code segment with hs_code and records hs_master. After a valid repeated START, subsequent segments carry hs_mode and the same master ID until STOP or decoder reset. A High-speed master code with ACK or payload is malformed. These segments use the raw I2C transfer stream.

The example sends a repeated-START register read to a seven-bit target followed by a read from a ten-bit target.

~~~systemverilog
  import i2c_vip_pkg::*;
  task automatic example(i2c_agent agent);
    i2c_combined_transfer_seq seq=new();
    seq.command.p_hs_master=3;
    seq.command.p_prefix_ticks=8;
    seq.command.p_hs_ticks=1;
    seq.command.p_addresses='{7'h50,7'h50,10'h2a5};
    seq.command.p_ten='{0,0,1};
    seq.command.p_reads='{0,1,1};
    seq.command.p_lengths='{1,4,2};
    seq.command.p_outgoing='{8'h20};
    seq.command.p_budget=4000;
    seq.start(agent.sequencer);
  endtask
~~~


Runtime qualification remains NOT_RUN.

## High-speed retry

See [Retry mixed I2C transfers with a fresh High-speed master code](hs_retry.md). Runtime qualification remains NOT_RUN.

## High-speed pointer and page access

See [Run I2C pointer access and page polling with High-speed signaling](hs_pointer.md). Runtime qualification remains NOT_RUN.
