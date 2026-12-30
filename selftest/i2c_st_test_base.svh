class i2c_st_test_base;
  static function void check_defaults();
    i2c_item item=new();
    if (!i2c_counterpart::matches(item)) $fatal(1,"Default request changed");
  endfunction
endclass
