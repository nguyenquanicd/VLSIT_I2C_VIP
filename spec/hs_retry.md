# High-speed retry

Set `p_hs_master` to 0 through 7 on `i2c_retry_combined_seq.command` and configure `p_prefix_ticks` and `p_hs_ticks`. A direct `retry_combined` caller can supply the same controls after the status output. The default master index of -1 retains the original transfer cadence.

Each attempt waits for the bus to become free. After the configured backoff it sends a fresh master code at the prefix cadence, expects a NACK, and issues a repeated START before addressing a target at the High-speed cadence. The address and data segments may combine seven-bit and ten-bit targets. An unexpected ACK of the master code stops the operation with status 8.

The common deadline counts reference cycles for acquisition, backoff, both cadences and stretching. Arbitration loss can allow another attempt. Address NACK can allow another attempt with `p_retry_address_nack` enabled. The existing address acceptance safeguard stops replay unless the caller explicitly sets `p_allow_replay`. A data NACK ends the command. The example leaves replay disabled for a ten-bit pointer write followed by a read.


~~~systemverilog

  import i2c_vip_pkg::*;
  task automatic high_speed_retry(i2c_agent agent);
    i2c_retry_combined_seq seq=new();
    seq.command.p_addresses='{10'h2a5,10'h2a5};
    seq.command.p_ten='{1,1};
    seq.command.p_reads='{0,1};
    seq.command.p_lengths='{1,2};
    seq.command.p_outgoing='{8'h20};
    seq.command.p_hs_master=3;
    seq.command.p_prefix_ticks=8;
    seq.command.p_hs_ticks=1;
    seq.command.p_budget=6000;
    seq.command.p_backoff='{16,32};
    seq.command.p_retry_address_nack=1;
    seq.start(agent.sequencer);
  endtask

~~~


Runtime qualification remains NOT_RUN.
