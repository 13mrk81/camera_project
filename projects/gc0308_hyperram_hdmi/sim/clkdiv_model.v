// Behavioral model of Gowin CLKDIV for unit simulation only.
module CLKDIV #(
    parameter DIV_MODE = "2"
) (
    input RESETN,
    input HCLKIN,
    output reg CLKOUT,
    input CALIB
);
    initial CLKOUT = 1'b0;
    always @(posedge HCLKIN or negedge RESETN) begin
        if (!RESETN)
            CLKOUT <= 1'b0;
        else if (CALIB && DIV_MODE == "2")
            CLKOUT <= ~CLKOUT;
    end
endmodule
