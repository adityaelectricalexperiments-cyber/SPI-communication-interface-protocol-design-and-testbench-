// Code your testbench here
// or browse Examples
// Code your testbench here
// or browse Examples
interface spi_m;
  logic clk;
  logic rst;
  logic newd;
  logic [7:0] din;
  logic [7:0] dout;
  logic done;
  logic sclk;
endinterface

class transaction;
  rand bit[7:0] din;
  rand bit newd;
  bit [7:0] dout;
  bit done;
  
  constraint new_data{ newd dist{1:=50,0:=50};}
  
  function void display(input string tag);
    $display("[%0s]:din:[%0d]:dout:[%0d]:newd:[%0d]:done:[%0d]",tag,din,dout,newd,done);
  endfunction
  function transaction copy();
    copy=new();
    copy.din=this.din;
    copy.newd=this.newd;
    copy.dout=this.dout;
    copy.done=this.done;
  endfunction
endclass


class generator;
  transaction t;
  mailbox#(transaction) mbx;
  int count;
  event next;
  event done;
  event dnext;
  
  function new(mailbox#(transaction) mbx);
    this.mbx=mbx;
    t=new();
  endfunction
  
  task run();
    repeat(count)begin
      assert(t.randomize())else $error("randomization failed!");
      t.display("GEN");
      mbx.put(t.copy());
      @(dnext);
      @(next);
    end
    ->done;
  endtask
endclass

class driver;
  virtual spi_m m;
  transaction tr;
  mailbox#(transaction) mbx;
  mailbox#(bit[7:0]) mbdx;
  bit[7:0] din;
  event dnext;
  function new(mailbox#(transaction) mbx,mailbox#(bit[7:0]) mbdx);
    this.mbx=mbx;
    this.mbdx=mbdx;
  endfunction
  
  task reset();
    @(posedge m.clk);
    m.rst<=1'b1;
    m.newd<=1'b0;
    m.din<=8'h00;
    repeat(10)@(posedge m.clk);
    m.rst<=1'b0;
    repeat(5)@(posedge m.clk);
    $display("[DRV]:Reset done!");
  endtask
  
  task run();
    forever begin
      mbx.get(tr);
      m.newd<=1'b1;
      m.din<=tr.din;
      mbdx.put(tr.din);
      @(posedge m.sclk);
      m.newd<=1'b0;
      @(posedge m.done);
      $display("[DRV]:newd:[%0d]:din:[%0d]",tr.newd,tr.din);
      ->dnext;
    end
  endtask
endclass


class monitor;
  virtual spi_m m;
  mailbox#(bit[7:0]) mbx;
  bit[7:0] srx;
  
  function new(mailbox#(bit[7:0]) mbx);
    this.mbx=mbx;
  endfunction
  
  task run();
    forever begin
      @(posedge m.sclk);
      @(posedge m.done);
      srx=m.dout;
      @(posedge m.sclk);
      $display("[MON]:Data received:[%0d]",srx);
      mbx.put(srx);
    end
  endtask
endclass


class scoreboard;
  mailbox#(bit[7:0]) dmbx;
  mailbox#(bit[7:0]) mmbx;
  bit[7:0] dd;
  bit[7:0] md;
  event next;
  
  function new(mailbox#(bit[7:0]) dmbx,mailbox#(bit[7:0]) mmbx);
    this.dmbx=dmbx;
    this.mmbx=mmbx;
  endfunction
  
  
  task run();
    forever begin
      dmbx.get(dd);
      mmbx.get(md);
      if(dd==md)begin
        $display("----------------------");
        $display("[SCO]:Data matched!");
        $display("----------------------");
      end
      else begin
        $display("-----------------------");
        $display("[SCO]: Data missmatched!");
        $display("------------------------");
      end
      ->next;
    end
  endtask
endclass
      
class environment;
  virtual spi_m m;
  generator gen;
  driver drv;
  monitor mon;
  scoreboard sco;
  event done;
  event next;
  event dnext;
  mailbox#(transaction) mbx;
  mailbox#(bit[7:0]) dbx;
  mailbox#(bit[7:0]) tbx;
  
  function new(virtual spi_m m);
    mbx=new();
    dbx=new();
    tbx=new();
    gen=new(mbx);
    drv=new(mbx,dbx);
    mon=new(tbx);
    sco=new(dbx,tbx);
    this.m=m;
    drv.m=this.m;
    mon.m=this.m;
    drv.dnext=dnext;
    gen.dnext=dnext;
    gen.next=next;
    sco.next=next;
    
  endfunction
  
  task pre_test();
    drv.reset();
  endtask
  
  task test();
    fork
      gen.run();
      drv.run();
      mon.run();
      sco.run();
    join
  endtask
  
  task post_test();
    wait(gen.done.triggered);
    $finish();
  endtask
  
  task run();
    pre_test();
    fork
      test();
      post_test();
    join
  endtask
  
  
endclass

module topp;
  spi_m m();
  top dut(m.clk,m.rst,m.newd,m.din,m.dout,m.done);
  environment e;
  
  initial m.clk<=0;
  always#10m.clk<=~m.clk;
  assign m.sclk=dut.uut1.sclk;
  
  
  initial begin
    e=new(m);
    e.gen.count=10;
    e.run();
  end
  
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars;
  end
endmodule
    
      
      
    
      
      
  
    
  
    