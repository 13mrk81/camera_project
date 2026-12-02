# Gowin EDA Tcl Console. Run with gw_sh build_live.tcl from any directory.
set project_dir [file dirname [file normalize [info script]]]
if {[catch {
    open_project [file join $project_dir gc0308_live_hdmi.gprj]
    set_option -top_module gc0308_live_hdmi_top
    set_option -place_option 1
    set_option -route_option 1
    set_option -clock_route_order 0
    run all
} error_message]} {
    puts stderr $error_message
    exit 1
}
