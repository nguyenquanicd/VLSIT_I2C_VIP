# High-speed combined transfers

Use i2c_combined_transfer_seq with p_hs_master in the range 0 through 7. The default -1 selects the original operation. For direct combined_transfer calls, the optional master index and the prefix and High-speed tick multipliers follow use_pec. PEC and this High-speed profile cannot be combined in one call.

After acquiring an idle bus, the controller sends START and the High-speed master code at prefix_ticks reference clocks per timing step. A released ninth bit is required. An unexpected ACK ends the command with status 8 and STOP. Arbitration loss releases the bus without STOP. On a valid NACK the controller changes to hs_ticks while SCL is low and issues repeated START. Subsequent seven- or ten-bit address segments use that cadence through STOP. Both multipliers must be positive and the prefix multiplier must be at least the High-speed multiplier.

The deadline remains measured in reference cycles and applies to both cadences and any clock stretching. The digital interface uses open-drain pins. Select the reference clock and multipliers for the link and provide appropriate pull-ups. The analog Hs-mode current-source behavior and electrical timing need a separate harness model. See [NXP UM10204 High-speed mode](https://assets.nexperia.com/documents/user-manual/UM10204.pdf#page=39).

### Controller current-source control

Observe `i2c_if.hs_scl_current_source` to control an optional Hs SCL rise-assist model in the harness. It stays low during the F/S master code and its ninth clock. After a valid master-code NACK, the signal first asserts when the controller releases SCL and the resolved clock reaches HIGH before the first Repeated START. After each Repeated START and address or data ACK/NACK, the next release again waits for resolved HIGH before asserting. During intervening Hs clocks it can assert as soon as the controller releases its local SCL pull-down. STOP, reset and attempt cleanup clear the control. A controller that loses arbitration in the master code never asserts it.

Keep the SCL pull-up and open-drain connection in the harness. The signal requests additional pull-up current while the local SCL output is released. A harness modeling voltages and capacitive loads supplies that electrical behavior. Use the Hs segment when a mixed-speed bridge is present. Runtime qualification remains NOT_RUN.

[NXP UM10204 §§5.3.2–5.3.3, Hs current-source timing](https://assets.nexperia.com/documents/user-manual/UM10204.pdf#page=39)

The passive monitor marks the initial code segment with hs_code and records hs_master. After a valid repeated START, subsequent segments carry hs_mode and the same master ID until STOP or decoder reset. A High-speed master code with ACK or payload is malformed. These segments use the raw I2C transfer stream.

Use the [mixed-speed bus bridge](hs_bridge.md) when High-speed traffic shares a harness with a separate Standard/Fast segment.

## High-speed target clock stretching after ACK

Set `hs_target_enabled=1` on `i2c_responder_if` before serving an Hs-capable target. A master code with a released ninth bit followed by Repeated START opens the Hs session. STOP or reset closes it. The responder reports the preamble as `HIGH_SPEED_MASTER_CODE` and marks raw and storage access packets with `hs_mode`. Seven-bit and ten-bit address selection use the existing address decoder. Devices on this segment must reserve the master-code headers `00001xxx`; they overlap the SMBus Host Notify wire header at address 08h.

During Hs, the responder applies configured raw and storage delays only from the falling edge after an ACK, before the next byte. A prequeued raw response can still NACK the address using `code[0]`. For a deferred ticket or blocking mailbox reply, the responder first ACKs a matched address and then stretches in the following LOW interval while awaiting the response. `hs_reply_cycles` bounds that wait in reference edges and defaults to 10000. Zero leaves the wait subject to interface reset and any configured bus timeout. A deferred rejection or timeout releases read data or NACKs the first write byte, and the target reports the outcome in its request mailbox. A busy storage target continues to NACK its address.

The Hs target service handles raw I2C and storage transactions. SMBus management and command routes are available in F/S mode. Connect resolved SDA and SCL with a reference clock that supports the selected Hs cadence. The analog current-source pull-up is a testbench responsibility. Runtime qualification remains NOT_RUN.

### Passive High-speed stretch observation

Set `i2c_cfg.observe_hs_target_stretch=1` and connect the target's local SCL pull-down indication to `smb_monitor_target_stretch_low` on the monitor interface. This uses the same endpoint probe as the passive SMBus timing measurement. Keep `en_monitor_ap` enabled and subscribe to `agent.monitor.hs_stretches`. The check starts at the Repeated START after a valid High-speed master code and stops at STOP or monitor reset.

Each record includes the segment, zero-based octet, one-based next bit slot, previous ninth-bit sample and sampled start and finish times. `after_ninth` identifies the LOW interval immediately following the address or data acknowledgement clock. A hold during an address or data bit, during the acknowledgement clock itself, or while resolved SCL is sampled HIGH is flagged. The decoded segment reports `hs_stretch_intervals` and `hs_stretch_violations`. A logic X or Z on the probe invalidates measurement coverage for that segment, and a boundary or reset closes any still-open record. Choose a sampling rate that resolves both SCL and the target pull-down indication. The reported intervals are digital pin observations of the connected target.

[NXP UM10204 §§5.3.1–5.3.2, High-speed clock stretching](https://assets.nexperia.com/documents/user-manual/UM10204.pdf#page=37)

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
