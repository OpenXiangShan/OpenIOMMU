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

module iommu_atd_inv_entry #(
    parameter  FIFO_IDX_WIDTH              = 4,
    parameter  INV_INFLY_NUM               = 2**FIFO_IDX_WIDTH,
    parameter type          INVALID_REQ_TYPE            = logic,
    parameter  SPARE_PARAM                 = 0
)(                                                      
                                             
    input  logic                                        clk                     ,
    input  logic                                        rstn                    ,
    // UPDATE IF                                           
    input  logic                                        update_i                ,
    input  logic                                        inv_req_valid_i         ,
    input  INVALID_REQ_TYPE                             inv_req_i               ,
    input  logic                                        inv_req_is_fence_i      ,
    // TLB_CACHE                                        
    output logic                                        inv_tlbcache_req_valid_o,
    input  logic                                        inv_tlbcache_req_ready_i,
    output INVALID_REQ_TYPE                             inv_tlbcache_req_o      ,
    input  logic [3:0]                                  inv_tlbcache_ack_valid_i,
    //                                                  
    output logic                                        valid_o                 ,
    input  logic [INV_INFLY_NUM-1:0]                    valid_i                 ,
    input  logic [INV_INFLY_NUM-1:0]                    depend_bits_i           ,
    output logic                                        depend_bit_o            ,
    //                                                  
    input  logic                                        spare_in
);
//=== Declare
    localparam S_IDLE                                   = 3'b000;
    localparam S_WAIT_CACHE                             = 3'b001;
    localparam S_WAIT_FENCE                             = 3'b101;
    localparam S_WAIT_ACK                               = 3'b110;
                                                        
    logic [2:0]                                         cs, ns;
                                                        
    logic                                               inv_req_is_fence_store;
                                                        
    logic [INV_INFLY_NUM-1:0]                           depend_status, depend_bits;

    logic [3:0]                                         inv_ack_got_flag;

//=== MainCode

//=== FSM Stage1
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            cs <= S_IDLE;
        else
            cs <= ns;
    end

//=== FSM Stage2
    always@(*) begin
        case(cs)
        S_IDLE      : begin
            if(update_i) begin
                if(inv_req_is_fence_i)
                    ns = S_WAIT_FENCE;
                else
                    ns = S_WAIT_CACHE;
            end
            else
                ns = S_IDLE;
        end
        S_WAIT_CACHE: begin
            if(inv_tlbcache_req_ready_i)
                ns = S_WAIT_ACK;
            else
                ns = S_WAIT_CACHE;
        end
        S_WAIT_ACK: begin
            if(inv_ack_got_flag==4'b1111)
                ns = S_IDLE;
            else
                ns = S_WAIT_ACK;
        end
        S_WAIT_FENCE: begin
            if(depend_status == 'd0)
                ns = S_IDLE;
            else
                ns = S_WAIT_FENCE;
        end
        default: ns = S_IDLE;
        endcase
    end

//=== FSM Stage3
//=== valid_o ===
    assign valid_o = (cs != S_IDLE);

//=== depend_bits
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            depend_bits <= 'b0;
        else if((ns != S_IDLE) && (cs == S_IDLE))
            depend_bits <= depend_bits_i;
        else begin
            for(int unsigned kk=0; kk<INV_INFLY_NUM; kk++) begin
                if(depend_bits[kk] & (~valid_i[kk]))
                    depend_bits[kk] <= 1'b0;
            end
        end
    end
    //assign depend_status = depend_bits & valid_i;
    assign depend_status = depend_bits;

//=== depend_bit_o
    assign depend_bit_o = inv_req_valid_i & valid_o & inv_req_is_fence_i;

//=== REQ out
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            inv_tlbcache_req_valid_o<= 1'b0;
            inv_tlbcache_req_o      <= 'd0;
        end
        else begin
            if(inv_tlbcache_req_valid_o & ~inv_tlbcache_req_ready_i)
                inv_tlbcache_req_valid_o <= 1'b1;
            else begin
                if(cs==S_IDLE & ns==S_WAIT_CACHE) begin
                    inv_tlbcache_req_valid_o<= 1'b1;
                    inv_tlbcache_req_o      <= inv_req_i;
                end
                else if(cs==S_WAIT_CACHE & ns==S_WAIT_ACK) begin
                    inv_tlbcache_req_valid_o<= 1'b0;
                end
            end
        end
    end

//=== ack_got_flag
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            inv_ack_got_flag <= 4'b0000;
        end
        else begin
            if(cs!=S_WAIT_CACHE & ns==S_WAIT_CACHE)
                inv_ack_got_flag <= 4'b0000;
            else begin
                for(int unsigned a=0; a<4; a++) begin
                    if(inv_tlbcache_ack_valid_i[a])
                        inv_ack_got_flag[a] <= 1'b1;
                end
            end
        end
    end

endmodule




