# Register and EEPROM target policies

Call configure_storage before serve(). Leave it uncalled for normal queued replies. The target uses the existing 7-bit or 10-bit decoder. Enable seven-bit ARP for an assignable storage address. Use a distinct SMBus alias on the same responder for SMBus commands. Keep blocking_reply disabled for storage. ticket_mode applies to SMBus reads on the alias. Provide resolved pull-ups and connect the controller to the same bus.

```systemverilog
  logic clk,rst_n,scl_low,sda_low;
  tri1 scl,sda;
  assign scl=scl_low?1'b0:1'bz;
  assign sda=sda_low?1'b0:1'bz;
  i2c_responder_if peer(clk,rst_n,scl,sda,scl_low,sda_low);
  initial begin
    peer.address=7'h50;
    peer.configure_storage(2,65536,64,1,5000000.0);
    peer.storage[16'h1200]=8'hca;
    peer.storage[16'h1201]=8'hfe;
    peer.serve();
  end
```

## Configuration

Arguments in order are pointer width in bytes (1 through 4), capacity in bytes, page size, on_stop, write_ns and lsb_first. Capacity must fit the pointer. A nonzero page must divide capacity. The default page size of zero allows linear writes. The default pointer order is most significant byte first. Preload storage by byte address. Unwritten locations return storage_fill, initially FFh. storage_wait_cycles stretches the final address ACK, each write ACK and the start of each read byte in reference clock cycles.

The example selects address 50h, 64 KiB, 64-byte pages and a 5 ms busy interval. Write 12h then 00h as the two pointer bytes. Issue repeated START with the read address, ACK the first byte and NACK the second to request CAh and FEh. For immediate register semantics use configure_storage(1,256) instead.

## Transaction behavior

- An address-only write leaves the pointer unchanged. A complete pointer takes effect before repeated START. Incomplete pointers and out-of-range values preserve the previous pointer. The latter receive NACK on the final pointer byte.
- Each clocked read byte advances the pointer, including the final byte terminated by controller NACK. Reads wrap at capacity. Writes wrap within the selected page when enabled. Set storage_protected to NACK payload while permitting pointer selection.
- Immediate mode applies accepted bytes at ACK. STOP mode stages accepted bytes and commits at STOP. The last write to a wrapped location wins. Repeated START after staged payload discards the pending page and restores its starting pointer. A pointer-only repeated START retains the new pointer.
- After a STOP commit, matched addresses receive NACK until busy_until. The ten-bit selection prefix still participates in shared address decoding. Poll the full address. Readback is available when the busy interval expires.
- Reset drops staged data, clears the busy interval and restores the pointer to zero. Committed bytes and counters persist.

## Observations

requests publishes one snapshot per matched segment, including pointer and rejected bytes. side records the sampled acknowledge bit. code bits 0 through 3 flag busy address rejection, rejected write byte, incomplete pointer and discarded page respectively. storage_reads counts transmitted bytes. storage_writes counts committed locations per update, including only the last value per address within one staged page. busy_nacks and discarded_pages count rejected polls and cancelled pages.

These policies supply stimulus. Device-specific page behavior and timing require explicit configuration. Runtime qualification remains NOT_RUN.

## Controller pointer transfers

See [controller API and sequence](pointer_controller.md) for pointer byte order, write handling and repeated START reads.

## High-speed pointer and page access

See [Run I2C pointer access and page polling with High-speed signaling](hs_pointer.md). Runtime qualification remains NOT_RUN.

## Storage with SMBus ARP and command routing

See [I2C storage with SMBus ARP and command routing](arp_storage.md). Runtime qualification remains NOT_RUN.
