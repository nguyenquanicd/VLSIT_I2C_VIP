# Mixed-address repeated START transfers

Use combined_transfer on i2c_if or i2c_combined_transfer_seq on the active agent. Connect resolved open-drain lines with pull-ups. Start observation before the first controller START and release reset on an idle bus. The interface remembers START and STOP edges between calls. Two consecutive free reference samples precede the first START.

~~~systemverilog
  import i2c_vip_pkg::*;
  task automatic access_devices(i2c_agent agent);
    i2c_combined_transfer_seq seq=new();
    seq.command.p_addresses='{10'h2a5,10'h2a5,7'h32,7'h32};
    seq.command.p_ten='{1,1,0,0};
    seq.command.p_reads='{0,1,0,1};
    seq.command.p_lengths='{1,2,1,3};
    seq.command.p_outgoing='{8'h10,8'h22};
    seq.command.p_budget=2000;
    seq.start(agent.sequencer);
    $display("status %0d complete %0d counts %p read %p",seq.command.status,
       seq.command.p_completed,seq.command.p_counts,seq.command.p_incoming);
  endtask
~~~

## Controller

addresses, ten, reads and lengths have one entry per segment. Each address is an unshifted 7-bit or 10-bit number. The outgoing queue concatenates all write bytes. A zero-length write probes the address. Reads require at least one byte. Invalid lists are rejected before driving.

Each segment after the first starts with a repeated START. A new ten-bit read first selects the device with the write header and low address byte. A repeated read of the selected ten-bit address sends only the read header. Changing addresses reselects the target. The controller NACKs the last byte of each read segment. Normal completion and target NACK end with STOP. A controller losing arbitration releases both lines without generating STOP. There is no automatic replay of potentially side-effecting writes.

The reference clock must run throughout the call. budget covers bus acquisition, all segments, stretching and STOP in reference cycles. Set the UVM watchdog above that budget. A timeout releases the controller's outputs. Reset or recover the bus if another participant still holds a line. This clocked service does not synchronize arbitrary independent controller bit rates.

## Results

incoming contains read bytes in wire order. counts records successful byte handshakes per requested segment. completed counts finished segments. A rejected write byte or an unsuccessful final read NACK is excluded from the corresponding count.

| Status | Meaning |
|---|---|
| 0 | Complete |
| 1 | Invalid arguments |
| 2 | Address or write byte not acknowledged |
| 3 | Arbitration lost or released SDA failed to rise during transmission |
| 4 | Deadline expired |
| 5 | Unknown read sample or unsuccessful line release at restart, read termination or STOP |
| 6 | Interface reset during the direct call |

The UVM driver can abort a command independently. Inspect its completion field before consuming service outputs.

## Target

Supply a response per matched address phase. A standalone ten-bit read needs one policy for the write selection and another for the read header. Supply enough data for each read. The example uses two policies on each device.

Set byte_policy on i2c_responder_if to enable reply.side[i]. Bits 30 through 0 stretch SCL in reference cycles before driving a read byte or acknowledging a write byte. Bit 31 NACKs that write byte. Missing entries add no delay. The existing count limit still applies. Address delay and address NACK use delay_cycles and code[0].

Final notices include the bytes transferred, count and the sampled ninth-bit level in side[i][0]. A rejected write byte appears in the target notice with code[1] set. A normal read ends with the controller's NACK. Address tickets remain separate from final notices.

Functional qualification is deferred.

## Arbitration and polling

See [bounded retry of mixed I2C chains](retries.md) for backoff schedules, address polling and replay restrictions.

## Scripted packet error checking

See [Carry SMBus PEC across scripted repeated START segments](combined_pec.md). Runtime qualification remains NOT_RUN.

## High-speed combined transfers

See [Run I2C high speed master codes and repeated START transfers in one window](hs_combined.md). Runtime qualification remains NOT_RUN.

## High-speed retry

See [Retry mixed I2C transfers with a fresh High-speed master code](hs_retry.md). Runtime qualification remains NOT_RUN.

## Combined retry with PEC

See [Retain PEC through retries of combined I2C segment lists](retry_pec.md). Runtime qualification remains NOT_RUN.

## Reserved addresses

See [General Call and Device ID](reserved_address_services.md) for controller helpers, target policies and passive decoding.

See [START byte preamble](start_byte.md) for optional controller synchronization before a seven- or ten-bit chain.
