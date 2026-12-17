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
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// fifo that supports 
//     1. stored data targeted with a idx
//     2. pop data with idx matching
//     3. timely data ready flag indicates if data stored with idx==N with data_ready_o[N]
//
// used for W.DATA buffer and sequence control 
//
// all input wdata should coupled with a widx_i
// wdata coupled with same widx should input continuously, no id interleave support
//
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
module acd_idx_fifo #(
    parameter  FIFOTYPE         = 1'b0, // 0:FF 1:RAM
    parameter  DEPTH            = 32,
    parameter  WIDTH            = 64,
    parameter  IDX_WIDTH        = 3,
    parameter  IDX_NUM          = 2**IDX_WIDTH,

    parameter  SPARE_PARA       = 0
)(
    input  logic                            clk             ,
    input  logic                            rstn            ,

    input  logic                            push_i          ,
    output logic                            full_o          ,
    output logic                            afull_o         ,
    input  logic [WIDTH-1:0]                wdata_i         ,
    input  logic [IDX_WIDTH-1:0]            widx_i          ,
    input  logic                            wlast_i         ,

    input  logic                            pop_i           ,
    output logic                            empty_o         ,
    output logic                            aempty_o        ,
    output logic [WIDTH-1:0]                rdata_o         ,
    input  logic [IDX_WIDTH-1:0]            ridx_i          ,

    output logic [IDX_NUM-1:0]              data_ready_o    ,

    input  logic                            spare_in         
);

//=== Declare ===
    localparam PTR_WIDTH                    = $clog2(DEPTH);

    typedef struct packed {
        logic [PTR_WIDTH-1:0]               ptr;    // linked-list-pointer to the next data element
        logic                               s;      // the start of the data sqeuence,(the first data)
        logic [IDX_WIDTH-1:0]               fidx;
        logic                               v;
        logic [WIDTH-1:0]                   fdata;
    } fifo_t;

    fifo_t [DEPTH-1:0] fifo;

    logic [PTR_WIDTH-1:0]                   wptr, wnum, nxt_wptr, rptr, nxt_rptr;
    logic                                   write, read;

    logic                                   newstart;   // indicates that a new wdata_in sequence start

    logic                                   got_start_element;
    logic [DEPTH-1:0]                       got_start_element_mux;
    logic [PTR_WIDTH-1:0]                   got_start_ptr;

    logic [WIDTH-1:0]                       rdata_mux;
    logic                                   read_ff;
    logic [WIDTH-1:0]                       rdata_mux_ff;


//=== data_ready_o ===
    always@(*) begin
        data_ready_o = 'd0;
        for(int unsigned v = 0; v < IDX_NUM; v++) begin
            for(int unsigned w = 0; w < DEPTH; w++) begin
                if((fifo[w].fidx == v) & (fifo[w].v == 1'b1))
                    data_ready_o[v] = 1'b1;
            end
        end
    end

//=== fifo cnt ===
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            wnum <= 'd0;
        else begin
            case({write, read})
            2'b00: wnum <= wnum;
            2'b01: wnum <= wnum-1;
            2'b10: wnum <= wnum+1;
            2'b11: wnum <= wnum;
            default:wnum <= wnum;
            endcase
        end
    end

    assign full_o   = (wnum == DEPTH-'d1);
    assign empty_o  = (wnum == 'd0);
    assign afull_o  = (wnum == DEPTH-'d2);
    assign aempty_o = (wnum == 'd2);
    assign write    = push_i & (~full_o);
    assign read     = pop_i  & (~empty_o);

//=== WR ===
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            wptr <= 'd0;
        end
        else begin
            if(write) begin
                wptr <= nxt_wptr;
            end
        end
    end

    logic [DEPTH-1:0]       tmp_v_list0;
    logic [PTR_WIDTH:0]     q_add_wptr;
    logic [PTR_WIDTH-1:0]   tmp_v_list0_idx;
    always@(*) begin
        for(int unsigned q=0; q<DEPTH; q++) begin
            q_add_wptr      = q + wptr;
            tmp_v_list0_idx = PTR_WIDTH'(q_add_wptr);
            tmp_v_list0[q]  = fifo[tmp_v_list0_idx].v;
        end
    end
    always@(*) begin
        nxt_wptr = wptr;
        for(int unsigned Q=DEPTH-1; Q>0; Q--) begin
            if(tmp_v_list0[Q] == 1'b0)
                nxt_wptr = PTR_WIDTH'(Q + wptr);
        end
    end

//=== fifo ===
always@(posedge clk or negedge rstn) begin
    if(~rstn)
        newstart <= 1'b1;
    else begin
        if(write) begin
            if(newstart & ~wlast_i)
                newstart <= 1'b0;
            else if(~newstart & wlast_i)
                newstart <= 1'b1;
        end
    end
end

genvar i;
generate
    if(FIFOTYPE==1'b0) begin : ff_type_gen
        for(i=0; i<DEPTH; i++) begin : fifo_gen
            always@(posedge clk or negedge rstn) begin
                if(~rstn)
                    fifo[i] <= 'd0;
                else begin
                    if(read & nxt_rptr==i) begin
                        fifo[i].v <= 1'b0;
                    end
                    else if(write & wptr==i) begin
                        fifo[i].fdata   <= wdata_i;
                        fifo[i].fidx    <= widx_i;
                        fifo[i].v       <= 1'b1;
                        fifo[i].s       <= newstart;
                        fifo[i].ptr     <= nxt_wptr;
                    end
                end
            end
        end
    end
    else begin : ram_type_gen
        for(i=0; i<DEPTH; i++) begin : fifo_gen
            always@(posedge clk or negedge rstn) begin
                if(~rstn)
                    fifo[i] <= 'd0;
                else begin
                    fifo[i].fdata <= 'd0;
                    if(read & nxt_rptr==i) begin
                        fifo[i].v <= 1'b0;
                    end
                    else if(write & wptr==i) begin
//                        fifo[i].fdata   <= wdata_i;
                        fifo[i].fidx    <= widx_i;
                        fifo[i].v       <= 1'b1;
                        fifo[i].s       <= newstart;
                        fifo[i].ptr     <= nxt_wptr;
                    end
                end
            end
        end

        iommu_acd_wbuf_ram_wrap #(
        .AWIDTH    (PTR_WIDTH      ), // = 4,
        .DWIDTH    (WIDTH          )  // = 128
        ) U_fdata(
        .CLK            (clk            ),
        .WEA            (~write         ),
        .MEA            (~write         ),
        .ADDRA          (wptr           ),
        .DINA           (wdata_i        ),
        .MEB            (~read          ),
        .ADDRB          (nxt_rptr       ),
        .DOUTB          (rdata_mux      ) 
        );

    end
endgenerate

//=== RD ===
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            rptr            <= 'd0;
        else if(read) begin
            rptr <= fifo[nxt_rptr].ptr;
        end
    end

genvar gsp;
generate
    for(gsp=0; gsp<DEPTH; gsp++) begin : got_start_gen
        assign got_start_element_mux[gsp] = (fifo[gsp].v & fifo[gsp].s & fifo[gsp].fidx==ridx_i);
    end
endgenerate
    assign got_start_element = |got_start_element_mux;
    always@(*) begin
        got_start_ptr = 'd0;
        for(int unsigned i=0; i<DEPTH; i++) begin
            if(got_start_element_mux[i]) begin
                got_start_ptr = PTR_WIDTH'(i);
            end
        end
    end

    assign nxt_rptr = got_start_element ? got_start_ptr : rptr;

generate
    if(FIFOTYPE==1'b0) begin : ff_type_rdata_o_gen
        assign rdata_mux_ff = 'd0;
        assign rdata_mux = fifo[nxt_rptr].fdata;
        assign rdata_o   = rdata_mux;
    end
    else begin : ram_type_rdata_o_gen
        always@(posedge clk or negedge rstn) begin
            if(!rstn) begin
                read_ff     <= 1'b0;
                rdata_mux_ff<= 'd0;
            end
            else begin
                read_ff     <= read;

                if(read_ff)
                    rdata_mux_ff<= rdata_mux;
            end
        end
        assign rdata_o   = read_ff ? rdata_mux : rdata_mux_ff;
    end
endgenerate

endmodule
