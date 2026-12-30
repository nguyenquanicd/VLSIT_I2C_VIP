// Expected constructor values only. No DUT behavior.
class i2c_counterpart;
  static function bit matches(input i2c_item item);
    return {item.addr, item.data, item.read_en} === 16'd16714;
  endfunction
endclass
