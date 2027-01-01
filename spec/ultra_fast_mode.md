# I2C Ultra Fast-mode

The UFm Digital VIP uses a separate pair of push-pull pins, USCL and USDA. Connect one controller and one or more receive-only interfaces. Leave the open-drain I2C, High-speed and SMBus interfaces off the UFm net.

## Controller

Instantiate `i2c_ufm_controller_if` and call `write_chain` with the intended address, address-width and payload-length queues. Payload bytes are concatenated in segment order. Each segment starts with START or repeated START; the controller emits STOP after the final segment. The optional START byte inserts an initial 01h preamble and repeated START. Both address and payload bytes use eight data clocks and a ninth clock with USDA actively driven high.

~~~systemverilog
import i2c_ufm_pkg::*;

logic rst_n,uscl,usda;
i2c_ufm_controller_if source(rst_n,uscl,usda);
i2c_ufm_rx_if target(rst_n,uscl,usda);

initial begin
  int unsigned completed;
  status_t status;
  if (!target.configure_target(10'h123,1))
    $fatal(1,"UFm target configuration");
  wait(rst_n===1);
  source.write_chain('{10'h123,7'h24},'{1,0},'{2,1},
                     '{8'h10,8'h25,8'hc0},completed,status,1);
end
~~~

The default nominal bit period is 200 ns, with 100 ns LOW and 100 ns HIGH. Supply a custom `timing_t` for a slower or asymmetric clock. The controller checks the UFm digital minima for frequency, LOW and HIGH, START, STOP, data hold, setup and bus free. It reports completed segments and a status for completion, invalid input, another active request or reset. Completion describes the controller's waveform. Target acceptance can be observed through a target queue or an external feedback path.

The controller supports write-only seven- and ten-bit addressing. For General Call, use seven-bit address zero and one payload byte, 04h for hardware address programming or 06h for software reset. UFm uses a single controller and a unidirectional bus without ACK, arbitration or clock stretching.

## Target and passive capture

Configure a receive-only instance with `configure_target` to filter a seven- or ten-bit address. Read its `received` queue for matching well-formed segments. The optional General Call flags configure software reset and address programming. The optional strap address supplies the hardware-programmed value. A delivered General Call segment identifies software reset or address programming so an attached target policy can update its own state. Bit zero set on the General Call command does not select a UFm hardware-controller payload. Pin reset restores the configured initial address.

The `observed` queue publishes all decoded segments, with address and width, repeated START boundaries, START-byte context, ninth-bit samples, payload, truncation and reset information. It flags unsupported read headers, reserved addresses, an invalid ninth bit, incomplete bytes and illegal START-byte framing. Set `max_payload` to bound captured data per segment. Use one consumer for each mailbox.

## UVM

Use the existing `sim/i2c_vip.f`. Configure the `i2c_ufm_agent` monitor's `vif` with a virtual `i2c_ufm_rx_if`. For an active agent, configure its driver's `vif` with a virtual `i2c_ufm_controller_if`. Set `i2c_ufm_seq.command` fields and run the sequence on the agent sequencer. The monitor forwards decoded segments through its `transfers` analysis port. An application that uses target delivery can consume the independent `received` mailbox.

The interface models digital levels and elapsed times. Runtime qualification is deferred.

[NXP UM10204, UFm protocol](https://www.nxp.com/docs/en/user-guide/UM10204.pdf#page=21)

[NXP UM10204, UFm timing](https://www.nxp.com/docs/en/user-guide/UM10204.pdf#page=49)
