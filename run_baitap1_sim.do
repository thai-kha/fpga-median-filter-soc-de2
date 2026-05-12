vlib work
vmap work work

vlog compare_swap.v
vlog sort_network.v
vlog line_buffer.v
vlog sliding_window.v
vlog median_controller.v
vlog median_datapath.v
vlog median_core.v
vlog median_avalon_wrapper.v
vlog Median.v
vlog tb_baitap1_file_io.v

vsim -c -voptargs=+acc work.tb_baitap1_file_io
run -all
quit
