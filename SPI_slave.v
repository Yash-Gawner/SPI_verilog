module SPI_slave(
    input clk,
    input rst,
    input sclk, //here maasster genrates sclk and slave receive sclk so no need of this block
    input cs,
    input mosi,
    input [7:0]tx_data,

    output reg [7:0]rx_data,

    output miso,
    output reg tx_done

);

reg [7:0] tx_shift;
reg [7:0] rx_shift;
reg [2:0]bit_index;
reg [1:0] state , next_state;
reg sclk_d;

wire sclk_rise ; // data transmission
wire sclk_fall ; // data  reception

parameter IDLE     = 2'b00,
          TRANSFER = 2'b01,
          DONE     = 2'b10;

//saves the previous value of sclk
always @(posedge clk or posedge rst)begin

if(rst)
sclk_d <= 0;

else 
sclk_d <= sclk;
end

assign sclk_rise = sclk & ~sclk_d; // transmission 

assign sclk_fall = sclk_d & ~sclk; // reception

//DATA TRANSMISSION
always @(posedge clk or posedge rst)begin

if(rst)
tx_shift <= 0;

else if(state == IDLE && cs == 0 && bit_index == 0)  // cs == 0 means slave is selected
tx_shift <= tx_data;

else if(state == TRANSFER && sclk_rise && cs == 0)
tx_shift <= tx_shift << 1;

end

//DATA RECEPTION
always @(posedge clk or posedge rst)begin

if(rst)
rx_shift <= 0;

else if(state == IDLE && cs == 0)
rx_shift <= 0;

else if(state == TRANSFER && sclk_fall)
rx_shift <= {rx_shift[6:0] , mosi};

end

// BIT INDEXING
always @(posedge clk or posedge rst)begin

if(rst)
bit_index <= 0;

else if(state != TRANSFER)
bit_index <= 0;

else if (state == TRANSFER && sclk_fall && bit_index < 3'd7)
bit_index <= bit_index + 1;

end

// FSM
always @(posedge clk or posedge rst)begin

if(rst)
state <= IDLE;

else 
state <= next_state;
end

//next state logic 
always @(*) begin
next_state = state;

case(state)

IDLE : begin
if(cs == 0)
next_state = TRANSFER;

else 
next_state = IDLE;
end

TRANSFER : begin 
if(bit_index == 3'd7 && sclk_fall)
next_state = DONE ;

else 
next_state = TRANSFER;
end

DONE : begin 
next_state = IDLE;
end

default : next_state = IDLE;

endcase
end

assign miso = tx_shift[7];  // data is transmitted thirougn miso bit by bit 

// transmission logic
always @(posedge clk or posedge rst)begin
if(rst)
tx_done <= 0;

// here we use sclk fall not rise because fsm finish on sclk_fall
else if(bit_index == 3'd7 && sclk_fall ) 
tx_done <= 1;

else 
tx_done <= 0;
end

// reception logic 
always @(posedge clk or posedge rst)begin

if(rst)
rx_data <= 0;

else if(bit_index == 3'd7 && sclk_fall)
rx_data <= {rx_shift[6:0] , mosi};
end

endmodule