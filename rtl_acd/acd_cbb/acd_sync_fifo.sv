/***************************************************************************************
* Copyright (c) 2024 Beijing Institute of Open Source Chip (BOSC)
*
* OpenIOMMU is licensed under Mulan PSL v2.
* You can use this software according to the terms and conditions of the Mulan PSL v2.
* You may obtain a copy of Mulan PSL v2 at:
*          http://license.coscl.org.cn/MulanPSL2
*
* THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
* EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
* MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
*
* See the Mulan PSL v2 for more details.
***************************************************************************************/
module acd_sync_fifo #(
    parameter  FIFOTYPE         = 0,    // 0:FF 1:RAM
    parameter  WIDTH            = 128,
    parameter  DEPTH            = 32,

    parameter  SPARE_PARA       = 0
)(
    input  logic                            clk         ,
    input  logic                            rstn        ,

    input  logic                            push_i      ,
    output logic                            full_o      ,
    output logic                            afull_o     , // almost full
    input  logic [WIDTH-1:0]                wdata_i     ,

    input  logic                            pop_i       ,
    output logic                            empty_o     ,
    output logic                            aempty_o    ,
    output logic [WIDTH-1:0]                rdata_o     ,

    input  logic                            spare_in     
);

//=== Declare ===
    localparam PTR_WIDTH       = $clog2(DEPTH);
    logic [WIDTH-1:0]                       fifo [DEPTH-1:0];
    logic [PTR_WIDTH:0]                     wptr, rptr;
    logic                                   empty_int;
    logic                                   wr, rd, ram_rd, ram_rd_ff;
    logic [WIDTH-1:0]                       ram_rdata_o;
    logic [WIDTH-1:0]                       ram_rdata_f1, ram_rdata_f2;
    logic                                   ram_rdata_v1, ram_rdata_v2;
    logic                                   ram_rdata_wsel,ram_rdata_rsel;

//=== Main code ===
generate
    if(DEPTH=='d1) begin : depth_1
        assign full_o  = (wptr!=rptr);
        assign afull_o = 1'b1;
        assign empty_o = (wptr == rptr);
        assign aempty_o= 1'b1;
    end
    else begin
        if(FIFOTYPE=='d0) begin : ff_type
            assign full_o  = ((wptr[PTR_WIDTH-1:0] == rptr[PTR_WIDTH-1:0]) & (wptr[PTR_WIDTH] != rptr[PTR_WIDTH]));
            assign afull_o = (((wptr[PTR_WIDTH-1:0] + (PTR_WIDTH-1)'('d2)) == rptr[PTR_WIDTH-1:0]) & (wptr[PTR_WIDTH] != rptr[PTR_WIDTH]));
            assign empty_o = (wptr == rptr);
            assign aempty_o= (((wptr[PTR_WIDTH-1:0] - (PTR_WIDTH-1)'('d2)) == rptr[PTR_WIDTH-1:0]) & (wptr[PTR_WIDTH] == rptr[PTR_WIDTH]));
            assign empty_int= 1'b0;
        end
        else begin : dpram_type
            assign full_o   = ((wptr[PTR_WIDTH-1:0] == rptr[PTR_WIDTH-1:0]) & (wptr[PTR_WIDTH] != rptr[PTR_WIDTH]));
            assign afull_o  = (((wptr[PTR_WIDTH-1:0] + (PTR_WIDTH-1)'('d2)) == rptr[PTR_WIDTH-1:0]) & (wptr[PTR_WIDTH] != rptr[PTR_WIDTH]));
            assign empty_int= (wptr == rptr);
            assign empty_o  = ~(ram_rdata_v1 | ram_rdata_v2);
            assign aempty_o = ~(ram_rdata_v1 & ram_rdata_v2);
        end
    end
endgenerate

    assign wr       = push_i & ~full_o;
    assign rd       = pop_i & ~empty_o;

    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            wptr <= 'd0;
        else if(wr)
            wptr <= wptr + 'd1;
    end

generate
    if(FIFOTYPE=='d0) begin : rptr_gen_ff_type
        always@(posedge clk or negedge rstn) begin
            if(~rstn)
                rptr <= 'd0;
            else if(rd)
                rptr <= rptr + 'd1;
        end
        assign ram_rd = 1'b0;
        assign ram_rd_ff = 1'b0;
        assign ram_rdata_rsel = 1'b0;
        assign ram_rdata_wsel = 1'b0;
        assign ram_rdata_v1 = 'd0;
        assign ram_rdata_v2 = 'd0;
        assign ram_rdata_f1 = 'd0;
        assign ram_rdata_f2 = 'd0;
    end
    else begin : rptr_gen_dpram_type
        always@(posedge clk or negedge rstn) begin
            if(~rstn)
                rptr <= 'd0;
            else begin
                if(ram_rd)
                    rptr <= rptr + 'd1;
            end
        end
    
        assign ram_rd = ~empty_int &
                        (
                            ram_rd_ff ? (~ram_rdata_v1 & ~ram_rdata_v2) :
                                        (~ram_rdata_v1 | ~ram_rdata_v2)
                         );
    
        always@(posedge clk or negedge rstn) begin
            if(~rstn)
                ram_rd_ff <= 'd0;
            else
                ram_rd_ff <= ram_rd;
        end
    
        always@(posedge clk or negedge rstn) begin
            if(~rstn)
                ram_rdata_wsel<= 'd0;
            else begin
                if(ram_rd_ff)
                    ram_rdata_wsel <= ~ram_rdata_wsel;
            end
        end
    
        always@(posedge clk or negedge rstn) begin
            if(~rstn)
                ram_rdata_rsel <= 'd0;
            else begin
                if(rd)
                    ram_rdata_rsel <= ~ram_rdata_rsel;
            end
        end
    
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                ram_rdata_f1 <= 'd0;
                ram_rdata_v1 <= 'd0;
            end
            else begin
                if(rd & ram_rdata_rsel=='d0) begin
                    ram_rdata_v1 <= 1'b0;
                end
                else if(ram_rd_ff & ram_rdata_wsel=='d0) begin
                    ram_rdata_v1 <= 1'b1;
                    ram_rdata_f1 <= ram_rdata_o;
                end
            end
        end
    
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                ram_rdata_f2 <= 'd0;
                ram_rdata_v2 <= 'd0;
            end
            else begin
                if(rd & ram_rdata_rsel=='d1) begin
                    ram_rdata_v2 <= 1'b0;
                end
                else if(ram_rd_ff & ram_rdata_wsel=='d1) begin
                    ram_rdata_v2 <= 1'b1;
                    ram_rdata_f2 <= ram_rdata_o;
                end
            end
        end
    
    end
endgenerate

generate
    if(DEPTH=='d1) begin : fifo_depth_1
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                for(int unsigned k = 0; k < DEPTH; k++) begin
                    fifo[k] <= 'd0;
                end
            end
            else begin
                if(push_i & (~full_o)) begin
                    fifo[0] <= wdata_i;
                end
            end
        end
        assign rdata_o = fifo[0];
    end
    else begin
        if(FIFOTYPE==0) begin : fifo_gen_ff_type
            always@(posedge clk or negedge rstn) begin
                if(~rstn) begin
                    for(int unsigned k = 0; k < DEPTH; k++) begin
                        fifo[k] <= 'd0;
                    end
                end
                else begin
                    if(push_i & (~full_o)) begin
                        fifo[wptr[PTR_WIDTH-1:0]] <= wdata_i;
                    end
                end
            end
            assign rdata_o = fifo[rptr[PTR_WIDTH-1:0]];
        end
        else begin : fifo_gen_dpram_type
            assign rdata_o = ram_rdata_rsel ? ram_rdata_f2 : ram_rdata_f1;
    
            iommu_acd_wbuf_ram_wrap #(
            .AWIDTH    (PTR_WIDTH      ), // = 4,
            .DWIDTH    (WIDTH          )  // = 128
            ) U_fdata(
            .CLK            (clk                    ),
            .WEA            (~wr                    ),
            .MEA            (~wr                    ),
            .ADDRA          (wptr[PTR_WIDTH-1:0]    ),
            .DINA           (wdata_i                ),
            .MEB            (~ram_rd                ),
            .ADDRB          (rptr[PTR_WIDTH-1:0]    ),
            .DOUTB          (ram_rdata_o            ) 
            );
        end
    end
endgenerate

endmodule
