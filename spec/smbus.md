# SMBus command and target integration

The controller and target implement the transaction formats in [SMBus 3.3.1 sections 6.5.7 through 6.5.13](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=43). Use resolved SDA and SCL with pull-ups, one clock reference per endpoint and an idle bus at startup. Select a valid seven-bit address. Keep ten_bit off and enable smb_enabled on the target. Raw I2C target operation remains the default. ARP commands at 61h keep their separate handler.

For suspend-aware endpoints and a system manager that drives `SMBSUS#`, see [SMBus suspend and resume](smbus_suspend.md).

## Command table

Call set_smb_command on the interface or on i2c_responder after its vif is bound. Register before starting traffic. A return value of zero means an unsupported operation or invalid static response. Replacing an entry affects subsequent commands. Use one operation and PEC policy per command byte.

| Operation | Write argument after command | Static reply data |
|---|---|---|
| SEND_BYTE | None, the command itself is the byte | None |
| WRITE_BYTE, WRITE_WORD, WRITE_32, WRITE_64 | 1, 2, 4 or 8 bytes | None |
| READ_BYTE, READ_WORD, READ_32, READ_64 | None | 1, 2, 4 or 8 bytes |
| PROCESS_CALL | 2 bytes | 2 bytes |
| BLOCK_WRITE | 0 through 255 bytes | None |
| BLOCK_READ | None | 0 through 255 bytes |
| BLOCK_PROCESS_CALL | 0 through 255 bytes | Up to 255 minus the write argument length |
| RECEIVE_BYTE or QUICK_READ | No command phase | One or zero bytes respectively |

Supply data in wire order, low byte first for numeric fields. Pad shorter fixed-width values with zero. Omit address, count and PEC from reply data and host payload. The VIP generates framing. QUICK_WRITE requires no rule. QUICK_READ and RECEIVE_BYTE share one commandless slot, so choose one for a given test. Quick commands and HOST_NOTIFY omit PEC. The optional smb_max_block on each side defaults to 255 and may impose a smaller per-block and combined limit. A zero count ends a read with NACK unless PEC follows it.

~~~systemverilog
  import i2c_vip_pkg::*;
  import i2c_service_types::*;
  function automatic void configure_target(i2c_responder peer);
    i2c_responder_pkg::packet reply=new();
    reply.data='{32'h12,32'h34};
    peer.vif.smb_enabled=1;
    peer.vif.address=7'h20;
    if(!peer.set_smb_command(BLOCK_PROCESS_CALL,8'h42,1,reply))
      $fatal(1,"Invalid SMBus rule");
  endfunction
  task automatic call_target(i2c_agent host);
    i2c_smb_deadline_seq seq=new();
    seq.command.p_target=7'h20;
    seq.command.p_cmd=8'h42;
    seq.command.p_op=BLOCK_PROCESS_CALL;
    seq.command.p_pec=1;
    seq.command.p_budget=10ms;
    seq.command.p_payload='{8'h55,8'haa};
    seq.start(host.sequencer);
  endtask
~~~

Use separate host and target agents. Set a host time budget with smb_deadline. It covers the transaction and releases both lines on expiry. The target accepts a combined read only after the required write bytes and an immediate repeated START. The CRC includes both address bytes and the entire command and data sequence. Incorrect write PEC is NACKed on the wire. Unknown commands are NACKed at the command byte. For a static reply set code bit zero to request rejection. Set byte_policy to use side entries for stretch cycles and write-byte rejection. Write index zero is the command. Read index zero is the block count for block reads.

## Reactive responses and observations

Set ticket_mode to obtain a reactive read request while the target holds SCL low. A null registration reply is allowed for a dynamic rule. In the observed callback respond only to needs_reply using reply_to with the original ticket. Set the response data to the requested payload bytes. The target waits up to smb_reply_cycles reference edges for a reply, default 10000. Zero disables the deadline. A timeout invalidates the ticket, releases SCL and leaves the read address unacknowledged. Include delay_cycles and wire time in the host budget.

Each completed segment publishes a packet. The write and read parts of a combined operation are separate observations. meta identifies the operation and id carries the command. The read request mask queue contains the preceding process-call argument bytes. Completed data holds bytes after the address, including framing bytes. side records the sampled ACK bit per byte. Code 0 indicates completion, 1 a format or length error, 2 rejection or premature NACK, 3 arbitration loss, 5 a PEC mismatch and 6 a target reply timeout. The controller sees wire NACK as status 2 even if the target reports more detail.

## Multi-controller bus admission and read arbitration

Set `smb_controller_bus_free_time` on `i2c_if` to the `tBUF` for the selected SMBus speed to enable timed bus admission. The default zero keeps the existing immediate high-line check. After an observed STOP, the controller waits for both resolved lines to remain high through the shorter of the configured `tBUF` and `smb_controller_idle_high_time`. Without an observed STOP in the current high interval, it uses `smb_controller_idle_high_time`, which defaults to 50 µs. Any line transition interrupts the measured high interval. `smb_controller_admission_timeout` defaults to 500 ms and bounds acquisition. `smb_deadline` and the sequence watchdog may impose shorter limits. An acquisition timeout reports status 6 before START.

When a controller-receiver sends NACK after a count, data or PEC byte, it checks resolved SDA while SCL is high. If a competing controller drives an ACK, the losing controller releases both lines, discards its partial read and reports status 3. An unresolved SDA sample at that point reports status 7 and also releases the bus. Both outcomes skip STOP so the winning controller can finish. The caller may issue a new command through normal bus admission.

[SMBus 3.3.1 §§5.1.3 and 5.3.2](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=28)

## Notifications and alerts

Enable smb_host_notify on one managed responder to accept the Host Notify address 08h. Its observation id is the originating device address. The host-side HOST_NOTIFY operation takes that originating address as target and two data bytes.

For [SMBALERT# and ARA](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf) connect a shared open-drain alert net from each target's smbalert_drive_low output. Set that bit to signal an event. Use distinct target addresses and match smb_alert_pec with the controller PEC selection. Only pending targets acknowledge the read at 0Ch. They arbitrate while sending their own address. The winner clears pending on the final NACK. Other devices remain pending. Address writes to 0Ch receive no ACK.

### Drain SMBALERT# through repeated ARA reads

Connect the responder's `smbalert_drive_low` to an open-drain alert net and bind the resolved net to `smbalert_n` on the controller. Set `smb_alert_pending` on a target to request service. The optional `smb_alert_low_bit` sets bit 0 of its response octet, which can be zero or one. The upper seven bits remain the target address. Set the same ARA PEC policy on all participating targets and the controller.

~~~systemverilog
tri1 alert_n;
assign alert_n = first_target.smbalert_drive_low ? 1'b0 : 1'bz;
assign alert_n = second_target.smbalert_drive_low ? 1'b0 : 1'bz;
assign controller.smbalert_n = alert_n;
~~~

Start `i2c_smb_alert_drain_seq` or call `smb_alert_drain`. With `p_use_alert_pin=1`, a high line completes immediately and a low line triggers ARA reads until it is released. Clear `p_use_alert_pin` to poll using repeated ARA reads until the address is NACKed. The target arbitration determines the order of responses. Each entry of `p_records` retains the reporting address and the low bit. Only complete, valid replies are appended.

`p_budget` bounds the full drain in simulation time, and `p_max_responses` limits the number of accepted replies. When using the pin, the controller checks for release before reporting that the count limit is reached. When polling, reaching the limit leaves further alerts for another call. Configure the UVM watchdog to cover the full drain and check the inherited completion field before using command outputs after reset or watchdog cancellation.

| Status | Meaning |
| --- | --- |
| 0 | Alert line released or polling found no target |
| 1 | Invalid budget or response limit |
| 2 | ARA address NACK while SMBALERT# is still low |
| 3 | Bus busy or arbitration lost |
| 4 | Reset interrupted the direct call |
| 5 | PEC mismatch or an unknown PEC sample |
| 6 | Overall budget or configured SCL timeout expired |
| 7 | Invalid or unknown ARA data or SDA sample |
| 8 | SMBALERT# is unknown or undriven in pin mode |
| 9 | Response limit reached |

[SMBus 3.3.1, Appendix A and Figures 65–66](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=74)

Implementation only. Runtime qualification remains pending.

## Managed address reservations

See [managed ARP](managed_arp.md) for UDID-specific reservations, directed confirmation and recovery after interrupted assignment.

## Passive SMBus

See [Reconstruct registered SMBus commands and PEC from passive I2C segments](passive_smbus.md). Runtime qualification remains NOT_RUN.

## Scripted packet error checking

See [Carry SMBus PEC across scripted repeated START segments](combined_pec.md). Runtime qualification remains NOT_RUN.

## Storage with SMBus ARP and command routing

See [I2C storage with SMBus ARP and command routing](arp_storage.md). Runtime qualification remains NOT_RUN.

## Clock-low timeout and clock extension

See [SMBus target clock-low timeout](smbus_clock_timeout.md) for recovery from a continuous low interval on the resolved bus. Use the [cumulative target stretch limit](smbus_stretch_limit.md) to bound target-driven holds across a complete message. See [controller clock extension](smbus_controller_stretch.md) to schedule controller holds and apply a per-byte budget. The [controller SCL timeout](smbus_controller_clock_timeout.md) can abort an active command and attempt STOP recovery.
