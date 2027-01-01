# I2C sequenced operations

Select operations from i2c_service_types. The deadline and ARP calls take a time budget. Provide an address inventory for silent devices. Keep the outer watchdog longer than the command budget.

## Example inside a UVM task

```systemverilog
i2c_smbus_seq s = new();
s.command.p_op=i2c_service_types::READ_BYTE;
s.command.p_target='h32;
s.command.p_cmd=1;
s.command.p_use_pec=1;
s.start(agent.sequencer);
```

[Service commands](../uvm/i2c_services.svh)

| Sequence | Inputs | In/out | Outputs |
|---|---|---|---|
| [i2c_clear_bus_seq](bounded_bus_clear.md) | p_budget | — | p_released, p_pulses, status |
| i2c_smbus_seq | p_op, p_target, p_cmd, p_outgoing, p_use_pec | — | p_incoming, p_status |
| i2c_smb_deadline_seq | p_op, p_target, p_cmd, p_payload, p_pec, p_budget | — | p_result, p_status |
| i2c_named_command_seq | p_key, p_addr, p_payload, p_budget | — | p_result, p_status |
| i2c_arp_discover_seq | p_pool, p_budget | — | p_devices, p_status |
| i2c_arp_allocate_seq | p_candidates, p_budget | — | p_devices, p_status |
| i2c_arp_inventory_seq | p_allowed, p_occupied, p_budget | — | p_assigned, p_status |

## Dependent operations

Queue distinct i2c_item instances or the corresponding command classes (replace the final _seq with _cmd) in i2c_chain_seq.requests. The sequence locks the sequencer, clones each request and stores the completed copy in results. Override prepare_step to consume earlier results before sending the next request. first_error is zero based and defaults to −1. Set stop_on_error to zero to continue after a device error. Reset or watchdog abort always stops the chain.

Each service uses the existing active driver's hooks and watchdog. Configure all arguments explicitly. Use command.completion and command.status first. Output and in/out arguments may be stale after cancellation. Inspect protocol fields for device outcomes. Sequencer ownership does not imply a continuous chip select or a bus lock.


Runtime qualification remains deferred.


## Device discovery

[Reconcile SMBus ARP leases and support directed discovery and reset](discovery.md).

## Mixed-address transactions

See [repeated START chains, per-byte stretching and NACK control](combined_transfer.md).

## SMBus transactions

See [SMBus command and target integration](smbus.md) for block counts, PEC, 32-bit and 64-bit operations, Host Notify, alert arbitration and ticket timing.

## Arbitration and polling

See [bounded retry of mixed I2C chains](retries.md) for backoff schedules, address polling and replay restrictions.

## Managed address reservations

See [managed ARP](managed_arp.md) for UDID-specific reservations, directed confirmation and recovery after interrupted assignment.

## Pointer-based target

See [register and EEPROM policies](pointer_target.md) for immediate writes, repeated START reads, page programming and ACK polling.

## Controller pointer transfers

See [controller API and sequence](pointer_controller.md) for pointer byte order, write handling and repeated START reads.

## Passive SMBus

See [Reconstruct registered SMBus commands and PEC from passive I2C segments](passive_smbus.md). Runtime qualification remains NOT_RUN.

## Scripted packet error checking

See [Carry SMBus PEC across scripted repeated START segments](combined_pec.md). Runtime qualification remains NOT_RUN.

## High-speed combined transfers

See [Run I2C high speed master codes and repeated START transfers in one window](hs_combined.md). Runtime qualification remains NOT_RUN.

## High-speed retry

See [Retry mixed I2C transfers with a fresh High-speed master code](hs_retry.md). Runtime qualification remains NOT_RUN.

## Combined retry with PEC

See [Retain PEC through retries of combined I2C segment lists](retry_pec.md). Runtime qualification remains NOT_RUN.

## High-speed pointer and page access

See [Run I2C pointer access and page polling with High-speed signaling](hs_pointer.md). Runtime qualification remains NOT_RUN.
