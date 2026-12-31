# Page-safe I2C pointer transfers

Call pointer_transfer or run i2c_pointer_transfer_seq. Use command.p_ followed by each task argument name. Configure the target address, ten_bit, rd, offset, pointer_bytes, lsb_first, capacity in bytes, page_bytes and length. Supply exactly length payload bytes for writes or an empty queue for reads. The target and controller each need their own device parameters.

The example writes four bytes across the boundary between two 64-byte pages. The controller requests two bytes at offset 62 and two at offset 64. A zero page size enables linear writes. Pointer widths are one through four bytes. A transfer exceeding capacity is rejected before START. Combined reads write the pointer then issue repeated START and terminate the last byte with NACK. The ten-bit path retains address selection across the restart.

## Deadlines and side effects

budget covers all segments and polling in reference samples. After each completed write, including the last, poll_limit allows that many address-only probes. Zero disables polling. poll_gap adds consecutive free samples before each probe. Only an address NACK during a probe triggers another poll. Neither data NACK nor arbitration loss replays payload.

completed counts payload bytes in fully completed transfers, including a page awaiting readiness confirmation. chunks contains their lengths and polls reports the number of probes per chunk. Incoming bytes can include a partial read on failure. elapsed_ticks accumulates sampled budget usage. An interrupted write can have device effects beyond completed. Read back before retrying a non-idempotent operation.

Status 0 indicates completion, 1 invalid input, 2 NACK, 3 arbitration loss, 4 deadline, 5 line error, 6 reset and 7 polling exhaustion. See [pointer target](pointer_target.md) and [combined retries](retries.md).

## Interface example

```systemverilog
  import i2c_vip_pkg::*;
  task automatic page_example(virtual i2c_if bus);
    i2c_pointer_transfer_seq seq;
    logic [7:0] tx[$],rx[$];
    int unsigned chunks[$],polls[$],completed,elapsed,status;
    seq=new();
    tx='{8'h10,8'h11,8'h12,8'h13};
    bus.pointer_transfer(7'h50,0,0,62,2,0,65536,64,4,tx,
                         200000,100,8,rx,chunks,polls,completed,elapsed,status);
  endtask
```

Size the UVM driver watchdog for the entire operation. Runtime qualification remains NOT_RUN.

## High-speed pointer and page access

See [Run I2C pointer access and page polling with High-speed signaling](hs_pointer.md). Runtime qualification remains NOT_RUN.
