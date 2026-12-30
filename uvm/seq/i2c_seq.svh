class i2c_seq extends uvm_sequence #(i2c_item);
  `uvm_object_utils(i2c_seq)
  i2c_item transaction;
  function new(string name="i2c_seq"); super.new(name); endfunction
  task body();
    if(transaction==null) transaction=i2c_item::type_id::create("transaction");
    start_item(transaction); finish_item(transaction);
  endtask
endclass
