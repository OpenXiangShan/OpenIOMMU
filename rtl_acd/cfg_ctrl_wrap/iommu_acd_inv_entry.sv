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

/////////////////////////////////////////////////////////////////
// iommu_acd_inv_entry
/////////////////////////////////////////////////////////////////
module iommu_acd_inv_entry #(
    parameter   INV_IDX_WIDTH               = iommu_acd_pkg::INV_IDX_WIDTH,  // should not bigger than 4
    parameter   INV_INFLY_NUM               = 2**INV_IDX_WIDTH,
    parameter   INTERNAL_INV_IDX_WIDTH      = iommu_acd_pkg::INTERNAL_INV_IDX_WIDTH,
    parameter   BUS_INFLY_TOKEN_WIDTH       = iommu_acd_pkg::BUS_INFLY_TOKEN_WIDTH,
    parameter   BUS_INFLY_TOKEN_NUM         = 2**BUS_INFLY_TOKEN_WIDTH,
    parameter type          INVALID_REQ_TYPE            = iommu_acd_pkg::INVALID_REQ_TYPE,
    parameter   TLB_QIDX_WIDTH              = iommu_acd_pkg::TLB_QIDX_WIDTH,
    parameter   TLB_QUEUE_DEPTH             = 2**TLB_QIDX_WIDTH,
    parameter type          TLBQ2INV_TYPE               = iommu_acd_pkg::tlbq2inv_t,
    parameter   SPARE_PARAM                 = 0
)(                                                                                                    
    input  logic                                        clk,
    input  logic                                        rstn,
    input  logic [INV_IDX_WIDTH-1:0]                    idx,
    // T2C IF                                           
    input  logic                                        update_i,
    input  logic                                        inv_req_valid_i,
    input  INVALID_REQ_TYPE                             inv_req_i,
    input  logic                                        inv_req_is_fence_i,
    // C2T IF                                           
    output logic                                        msg_ivalid_o,
    input  logic                                        msg_iready_i,
    output iommu_acd_pkg::MSG_INV_ACK_TYPE              msg_idata_o,
    // TLB_CACHE                                        
    output logic                                        inv_tlbcache_req_valid_o,
    input  logic                                        inv_tlbcache_req_ready_i,
    output INVALID_REQ_TYPE                             inv_tlbcache_req_o,
    input  logic                                        inv_tlbcache_ack_valid_i,
    input  INVALID_REQ_TYPE                             inv_tlbcache_ack_i,
    // Info from TLBQUEUE                                      
    input  TLBQ2INV_TYPE                                qinfo2_inv_i,
    //                                                  
    output logic                                        valid_o,
    input  logic [INV_INFLY_NUM-1:0]                    valid_i,
    output logic                                        is_fence_o,
    output INVALID_REQ_TYPE                             content_o,
    input  logic [INV_INFLY_NUM-1:0]                    depend_bits_i,
    output logic                                        depend_bit_o,
    //
    input  logic [BUS_INFLY_TOKEN_NUM-1:0]              bh2inv_outstanding_list_i,
    input  logic [BUS_INFLY_TOKEN_NUM-1:0]              bh2inv_outstanding_rw_list_i,
    //                                                  
    input  logic                                        spare_in
);
//=== Declare
    localparam S_IDLE                                   = 3'b000;
    localparam S_WAIT_RDY                               = 3'b001;
    localparam S_WAIT_ACK                               = 3'b010;
    localparam S_ACK                                    = 3'b100;
    localparam S_WAIT_FENCE                             = 3'b101;
    localparam S_WAIT_TLBQ                              = 3'b111;
                                                        
    logic [2:0]                                         cs, ns;
                                                        
    INVALID_REQ_TYPE                                    inv_req_store;
    logic                                               inv_req_is_fence_store;
                                                        
    logic [INV_INFLY_NUM-1:0]                           depend_status, depend_bits;

    logic [BUS_INFLY_TOKEN_NUM-1:0]                     tdepend_status, tdepend_bits;


//=== FSM Stage1
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            cs <= S_IDLE;
        else
            cs <= ns;
    end

//=== FSM Stage2
    always@(*) begin
        ns = cs;
        case(cs)
        S_IDLE      : begin
            if(update_i) begin
//                if(~any_ongoing_trans_in_tlbq_i) begin
                    if(inv_req_is_fence_i)
                        ns = S_WAIT_FENCE;
                    else
                        ns = S_WAIT_RDY;
//                end
//                else begin
//                    ns = S_WAIT_TLBQ;
//                end
            end
            else begin
                ns = S_IDLE;
            end
        end
//        S_WAIT_TLBQ : begin
//            if(qdepend_status == 'd0) begin
//                if(inv_req_is_fence_store)
//                    ns = S_WAIT_FENCE;
//                else
//                    ns = S_WAIT_RDY;
//            end
//            else begin
//                ns = S_WAIT_TLBQ;
//            end
//        end
        S_WAIT_RDY  : begin
            if(inv_tlbcache_req_ready_i)
                ns = S_WAIT_ACK;
            else
                ns = S_WAIT_RDY;
        end
        S_WAIT_ACK  : begin
            if(inv_tlbcache_ack_valid_i)
                ns = S_ACK;
            else
                ns = S_WAIT_ACK;
        end
        S_ACK       : begin
            if(msg_iready_i)
                ns = S_IDLE;
            else
                ns = S_ACK;
        end
        S_WAIT_FENCE: begin
            if((depend_status == 'd0) & (tdepend_status == 'd0))
                ns = S_ACK;
            else
                ns = S_WAIT_FENCE;
        end
        default: ns = S_IDLE;
        endcase
    end


//=== FSM Stage3
//=== valid_o ===
    assign valid_o    = (cs != S_IDLE);
    assign is_fence_o = inv_req_is_fence_store;
    assign content_o  = inv_req_store;

//=== depend_bits
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            depend_bits <= 'b0;
        else if((ns != S_IDLE) && (cs == S_IDLE) && inv_req_is_fence_i)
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

    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            tdepend_bits <= 'b0;
        else if((ns != S_IDLE) && (cs == S_IDLE) && inv_req_is_fence_i) begin
            if(inv_req_i.pid_pscid[1:0]==2'b11)             // {PW,PR}=={1,1}
                tdepend_bits <= bh2inv_outstanding_list_i;
            else if(inv_req_i.pid_pscid[1:0]==2'b10)        // only PW
                tdepend_bits <= bh2inv_outstanding_list_i & bh2inv_outstanding_rw_list_i;
            else if(inv_req_i.pid_pscid[1:0]==2'b01)        // only PR
                tdepend_bits <= bh2inv_outstanding_list_i & (~bh2inv_outstanding_rw_list_i);
        end
        else begin
            for(int unsigned kk=0; kk<BUS_INFLY_TOKEN_NUM; kk++) begin
                if(tdepend_bits[kk] & (~bh2inv_outstanding_list_i[kk]))
                    tdepend_bits[kk] <= 1'b0;
            end
        end
    end
    //assign depend_status = depend_bits & valid_i;
    assign tdepend_status = tdepend_bits;


//=== depend_bit_o
    assign depend_bit_o = inv_req_valid_i & valid_o & inv_req_is_fence_i;


//=== REQ store
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            inv_req_store           <= 'd0;
            inv_req_is_fence_store  <= 'd0;
        end
        else if(cs==S_IDLE & ns!=S_IDLE) begin
            inv_req_store           <= inv_req_i;
            inv_req_is_fence_store  <= inv_req_is_fence_i;
        end
    end

//=== inv_req output
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            inv_tlbcache_req_valid_o <= 1'b0;
            inv_tlbcache_req_o       <= 'd0;
        end
        else begin
            if(cs!=S_WAIT_RDY & ns==S_WAIT_RDY) begin
                inv_tlbcache_req_valid_o    <= 1'b1;
                inv_tlbcache_req_o.idx      <= {1'b0, INTERNAL_INV_IDX_WIDTH'(idx)};
                inv_tlbcache_req_o.itype    <= inv_req_i.itype    ;
                inv_tlbcache_req_o.dv_gv    <= inv_req_i.dv_gv    ;
                inv_tlbcache_req_o.did_gscid<= inv_req_i.did_gscid;
                inv_tlbcache_req_o.pscv     <= inv_req_i.pscv     ;
                inv_tlbcache_req_o.pid_pscid<= inv_req_i.pid_pscid;
                inv_tlbcache_req_o.av       <= inv_req_i.av       ;
                inv_tlbcache_req_o.addr     <= inv_req_i.addr     ;
            end
            else
                inv_tlbcache_req_valid_o    <= 1'b0;
        end
    end

//=== ACK output
    assign msg_ivalid_o = (cs==S_ACK);
    assign msg_idata_o  = inv_req_is_fence_store ?  {56'd0, inv_req_store.idx[3:0], iommu_acd_pkg::MSGCODE_FENCE_ACK} :
                                                    {56'd0, inv_req_store.idx[3:0], iommu_acd_pkg::MSGCODE_INV_ACK};

endmodule
