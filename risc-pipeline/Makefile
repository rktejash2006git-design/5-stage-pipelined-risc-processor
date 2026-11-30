test:
	iverilog -g2012 -s tb_risc_core -o sim rtl/risc_core.v tb/tb_risc_core.v
	vvp sim

clean:
	rm -f sim pipeline.vcd
