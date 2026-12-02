# Gowin EDA Tcl Console. Run with gw_sh build.tcl from any directory.
set project_dir [file dirname [file normalize [info script]]]
if {[catch {
    open_project [file join $project_dir synthetic_camera_hdmi.gprj]
    set_option -top_module synthetic_camera_hdmi_top
    set_option -place_option 0
    set_option -route_option 1
    run all
} error_message]} {
    puts stderr $error_message
    exit 1
}
