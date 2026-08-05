module SPI_master(
    input clk,
    input rst,
    input tx_start,
    input miso,


    input [7:0]tx_data, //transmitting data

    output mosi, // master out slave in
    output reg cs, // chip select
    output reg sclk, // spi serial clock, putputbecause slave also use it
    output reg tx_done,  // tell us that transmission is done
    
   output reg [7:0]rx_data // receiving data
);

parameter IDLE = 2'b00,
          TRANSFER = 2'b01,
          DONE = 2'b10;

reg [1:0] state , next_state;
reg [7:0] rx_shift;
reg [7:0] tx_shift;
reg [2:0] bit_index; // use to see if data is transfer correctly (8 bits)
reg [23:0] clk_div;
reg sclk_d; // use to stro the previous value of sclk

wire sclk_rise; // data is received during sclk-rise(Rising Edge)
wire sclk_fall; // data is transmitted during sclk_fall(Falling Edge)

// we have to divide the clk because the 50MH fpga clk is to fast 
always @(posedge clk or posedge rst)begin
if(rst) begin
clk_div <= 0;
sclk <= 0;
end 

else if(clk_div == 24)begin
clk_div <= 0;
// because of this if condition the sclk clock will toglle only when data is transferring
// unnesserary toggle will not happen 
if(state == TRANSFER)
    sclk <= ~sclk;
else
    sclk <= 0;
end

else 
clk_div <= clk_div + 1;
end

// stores the previous value of sclk 
always @(posedge clk or posedge rst)begin
if(rst)
sclk_d <= 0;

else 
sclk_d <= sclk;
end

// during sclk rise the data wii be received
assign sclk_rise = sclk & ~sclk_d; 
//durind sclk fall the data will be transmitted
assign sclk_fall = sclk_d & ~sclk;

// DATA TRANSMISSION while sclk_fall
always @(posedge clk or posedge rst)begin
if(rst)begin
tx_shift  <= 0;
end 

// when the state is ideal and tx_start == 1 we put the data in shift register 
else if (state == IDLE && tx_start)begin
tx_shift <= tx_data ;
//rx_shift <= 0;
end

else if (state == TRANSFER && sclk_fall)begin
tx_shift <= tx_shift << 1; //here the register is shifted by 1 to left and we the the o/p ant shift_reg[7] only
//rx_shift <= {rx_shift[6:0],miso}; // here data is received bit by bit 
end
end

// DATA RECEIVER while sclk_rise
always @(posedge clk or posedge rst)begin
if(rst)begin
rx_shift  <= 0;
end

// when the state is ideal and tx_start == 1 we put shift register equal to zero 
else if (state == IDLE && tx_start) begin
rx_shift <= 0;
end

else if (state == TRANSFER && sclk_rise) begin
rx_shift <= {rx_shift[6:0] , miso}; // here data is received bit by bit 
end
end

//Bit Index // we cannot use bit_index in two seperate always block
always @(posedge clk or posedge rst)begin

if(rst)
bit_index <= 0;

else if(state == IDLE && tx_start)
bit_index <= 0;

else if(state == TRANSFER && sclk_fall && bit_index < 3'd7)
bit_index <= bit_index + 1;

end

// this is next state operation (FSM)
always @(posedge clk or posedge rst)begin 
if(rst)
state <= IDLE;

else 
state <= next_state ;
end


//next_state logic
always @(*)begin
next_state = state;

case(state)

IDLE : begin
if(tx_start)
next_state = TRANSFER;
else
next_state = IDLE;
end

TRANSFER : begin
if(sclk_fall && bit_index == 3'd7)// because the last bit transation occur at sclk_fall
next_state = DONE;
else 
next_state = TRANSFER;
end

DONE : begin 
next_state = IDLE;
end

default : begin
next_state = IDLE;
end

endcase
end

// chip select(cs)
always @(*) begin

case(state)

IDLE : cs = 1;     //slave ignore the SPI bus
TRANSFER : cs = 0; // slave become active
DONE : cs = 1;     // after all bits are transfered cs =1
default : cs = 1;

endcase
end

// by master out slave in data will transit one after another 
assign mosi = tx_shift[7];

// transmission logic 
always @(posedge clk or posedge rst)begin
  
  if(rst) begin
  tx_done <= 0;
  //rx_data <= 0;
  end

  else if(state == TRANSFER && sclk_fall && bit_index == 3'd7)begin
        tx_done <= 1;
        //rx_data <= rx_shift; // the whole data is output in ra_data 
  end

  else begin
    tx_done <= 0;
  end
end

// receiving logic 
always @(posedge clk or posedge rst)begin
  
  if(rst)
  rx_data <= 0;

  else if(state == TRANSFER && sclk_rise && bit_index == 3'd7)
        //rx_data <= rx_shift; // the whole data is output in ra_data(if we use this the las bit may lost so)
        rx_data <= {rx_shift[6:0], miso};

end

endmodule