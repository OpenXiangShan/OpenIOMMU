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

module iommu_atd_ptc_mtlb_bank_ack3 #(
    parameter   CACHE_TYPE                          = 0, // 0:DDTC, 1:PDTC
    parameter   BANK_TYPE                           = 2'b00,
    parameter type          BANK_REQ_TYPE                       = iommu_atd_cache_pkg::s2ptc_bank_req_t,
    parameter type          INVALID_REQ_TYPE                    = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    parameter type          LOOKUP_REQ_TYPE                     = iommu_atd_cache_pkg::s2ptc_lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE                     = iommu_atd_cache_pkg::s2ptc_lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE                     = iommu_atd_cache_pkg::s2ptc_update_req_t,
    parameter type          BANK_LKP_REQ_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_lkp_req_t,
    parameter type          BANK_LKP_ACK_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_lkp_ack_t,
    parameter type          BANK_UPD_REQ_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_upd_req_t,
    parameter type          BANK_UPD_ACK_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_upd_ack_t,
    parameter type          BANK_INV_REQ_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_inv_req_t,
    parameter type          BANK_INV_ACK_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_inv_ack_t,
    parameter   CABIN_LKP_IDX_WIDTH                 = iommu_atd_cache_pkg::S2PTC_CABIN_LKP_IDX_WIDTH,
    parameter   CABIN_UPD_IDX_WIDTH                 = iommu_atd_cache_pkg::S2PTC_CABIN_UPD_IDX_WIDTH,
    parameter   CABIN_INV_IDX_WIDTH                 = iommu_atd_cache_pkg::S2PTC_CABIN_INV_IDX_WIDTH,
    parameter   BANK_IDX_WIDTH                      = iommu_atd_cache_pkg::S2PTC_MAX_BANK_IDX_WIDTH,
    parameter   BANK_SET_IDX_WIDTH                  = iommu_atd_cache_pkg::S2PTC_MAX_BANK_SET_IDX_WIDTH,
    parameter   BANK_WAY_IDX_WIDTH                  = iommu_atd_cache_pkg::S2PTC_MAX_BANK_WAY_IDX_WIDTH,
    parameter   CABIN_LKP_NUM                       = 2**CABIN_LKP_IDX_WIDTH,
    parameter   CABIN_UPD_NUM                       = 2**CABIN_UPD_IDX_WIDTH,
    parameter   CABIN_INV_NUM                       = 2**CABIN_INV_IDX_WIDTH,
    parameter   BANK_NUM                            = 2**BANK_IDX_WIDTH,
    parameter   BANK_SET_NUM                        = 2**BANK_SET_IDX_WIDTH,
    parameter   BANK_WAY_NUM                        = 2**BANK_WAY_IDX_WIDTH,
    parameter type          MTLB_TAG_TYPE                       = iommu_atd_cache_pkg::s2ptc_mtlb_tag_t,
    parameter type          MTLB_ITAG_TYPE                      = iommu_atd_cache_pkg::s2ptc_mtlb_itag_t,
    parameter type          MTLB_UTAG_TYPE                      = iommu_atd_cache_pkg::s2ptc_mtlb_utag_t,
    parameter type          MTLB_DAT_TYPE                       = iommu_atd_cache_pkg::s2ptc_mtlb_dat_t_l,
    parameter   SPARE_PARAM                         = 0
)(                                                              
// IO
    input  logic                                                clk,
    input  logic                                                rstn,
    // REQ INPUT
    input  logic                                                bank_req_valid_i,
    output logic                                                bank_req_ready_o,
    input  BANK_REQ_TYPE                                        bank_req_i,
    // TAG INPUT
    input  logic                                                tag_valid_i,
    input  logic                                                tag_hit_i,
    input  MTLB_TAG_TYPE                                        tag_i,
    input  MTLB_ITAG_TYPE                                       itag_i,
    // RAM RDATA                                                
    input  logic [BANK_WAY_NUM-1:0]                             ram_valid_i,
    input  MTLB_DAT_TYPE  [BANK_WAY_NUM-1:0]                    dram_rdata_i,
    // LOOKUP ACK
    output logic [CABIN_LKP_NUM-1:0]                            lkp_ack_valid_o,
    output BANK_LKP_ACK_TYPE [CABIN_LKP_NUM-1:0]                lkp_ack_o,
    // UPDATE ACK                                               
    output logic [CABIN_UPD_NUM-1:0]                            upd_ack_valid_o,
    output BANK_UPD_ACK_TYPE [CABIN_UPD_NUM-1:0]                upd_ack_o,
    // INVALID ACK                                              
    output logic [CABIN_INV_NUM-1:0]                            inv_ack_valid_o,
    output BANK_INV_ACK_TYPE [CABIN_INV_NUM-1:0]                inv_ack_o,
    //
    input  logic                                                spare_in
);
//=== Declare ===
    logic                                                       req_is_lkp, req_is_upd, req_is_inv;

    logic                                                       req_valid;
    logic                                                       req_ready;
    BANK_REQ_TYPE                                               req;

    logic                                                       lkp_ack_valid;
    BANK_LKP_ACK_TYPE                                           lkp_ack;
    logic                                                       upd_ack_valid;
    BANK_UPD_ACK_TYPE                                           upd_ack;
    logic                                                       inv_ack_valid;
    BANK_INV_ACK_TYPE                                           inv_ack;

    MTLB_DAT_TYPE                                               dram_rdata_muxed;

    logic [CABIN_LKP_NUM-1:0]                                   req_lidx;
    logic [CABIN_UPD_NUM-1:0]                                   req_uidx;
    logic [CABIN_INV_NUM-1:0]                                   req_iidx;


//=== MainCode ===
//=== req decode
    assign req_valid        = bank_req_valid_i;
    assign req              = bank_req_i;
    assign bank_req_ready_o = req_ready;
    assign req_ready        = 1'b1;

    assign req_is_lkp       = req.typ==3'b001;
    assign req_is_upd       = req.typ==3'b010;
    assign req_is_inv       = req.typ==3'b100;

    assign req_do           = req_valid & req_ready;


//=== LKP ACK
    always@(*) begin
        dram_rdata_muxed = 'd0;
        for(int unsigned dr=0; dr<BANK_WAY_NUM; dr++) begin
            if(ram_valid_i[dr])
                dram_rdata_muxed = dram_rdata_i[dr];
        end
    end

generate
    if(BANK_TYPE=='d0) begin: l0_lkp_ack_gen
        if(CACHE_TYPE==0) begin : s2ptc_lkp_ack_gen
            always@(posedge clk or negedge rstn) begin
                if(~rstn) begin
                    lkp_ack_valid <= 1'b0;
                    lkp_ack       <= 'd0;
                    req_lidx      <= 'd0;
                end
                else begin
                    if(bank_req_valid_i & req_is_lkp) begin
                        lkp_ack_valid               <= 1'b1                 ;
                        req_lidx                    <= req.lidx             ;
                        lkp_ack.hit                 <= tag_hit_i            ;
                        lkp_ack.ack.idx             <= {4'd0, req.lkp.req.idx}      ;
                        lkp_ack.ack.lvl             <= 3'(BANK_TYPE)        ;
                        lkp_ack.ack.prefetched      <= tag_i.prefetched     ;
                        lkp_ack.ack.addr            <= tag_i.n ? {tag_i.addr[63:16], req.lkp.req.addr[15:12]} : tag_i.addr; // if svnapot active, replace ppn[15:12] to req.addr's vpn0[15:12] as this indicates the pte_positon for this translation
                        lkp_ack.ack.gscid           <= tag_i.gscid          ;
//                        lkp_ack.ack.pscid           <= tag_i.pscid          ;
//                        lkp_ack.ack.sxl             <= tag_i.sxl            ;
                        lkp_ack.ack.N               <= tag_i.n              ;
                        lkp_ack.ack.PBMT            <= dram_rdata_muxed.PBMT;
                        lkp_ack.ack.D               <= dram_rdata_muxed.D   ;
                        lkp_ack.ack.A               <= dram_rdata_muxed.A   ;
                        lkp_ack.ack.PPN             <= dram_rdata_muxed.PPN ;
                        lkp_ack.ack.PERM            <= dram_rdata_muxed.PERM;
                        lkp_ack.ack.V               <= dram_rdata_muxed.V   ;
                    end
                    else begin
                        lkp_ack_valid                 <= 1'b0;
                    end
                end
            end
        end
        else begin : s1ptc_lkp_ack_gen
            always@(posedge clk or negedge rstn) begin
                if(~rstn) begin
                    lkp_ack_valid <= 1'b0;
                    lkp_ack       <= 'd0;
                    req_lidx      <= 'd0;
                end
                else begin
                    if(bank_req_valid_i & req_is_lkp) begin
                        lkp_ack_valid               <= 1'b1                 ;
                        req_lidx                    <= req.lidx             ;
                        lkp_ack.hit                 <= tag_hit_i            ;
                        lkp_ack.ack.idx             <= {4'd0, req.lkp.req.idx}      ;
                        lkp_ack.ack.lvl             <= 3'(BANK_TYPE)        ;
                        lkp_ack.ack.prefetched      <= tag_i.prefetched     ;
                        lkp_ack.ack.addr            <= tag_i.n ? {tag_i.addr[63:16], req.lkp.req.addr[15:12]} : tag_i.addr;
                        lkp_ack.ack.gv              <= tag_i.gv             ;
                        lkp_ack.ack.gscid           <= tag_i.gscid          ;
                        lkp_ack.ack.pscid           <= tag_i.pscid          ;
                        lkp_ack.ack.sxl             <= tag_i.sxl            ;
                        lkp_ack.ack.N               <= tag_i.n              ;
                        lkp_ack.ack.PBMT            <= dram_rdata_muxed.PBMT;
                        lkp_ack.ack.D               <= dram_rdata_muxed.D   ;
                        lkp_ack.ack.A               <= dram_rdata_muxed.A   ;
                        lkp_ack.ack.PPN             <= dram_rdata_muxed.PPN ;
                        lkp_ack.ack.PERM            <= dram_rdata_muxed.PERM;
                        lkp_ack.ack.V               <= dram_rdata_muxed.V   ;
                    end
                    else begin
                        lkp_ack_valid                 <= 1'b0;
                    end
                end
            end
        end
    end
    else begin : nonl0_lkp_ack_gen
        if(CACHE_TYPE==0) begin : s2ptc_lkp_ack_gen
            always@(posedge clk or negedge rstn) begin
                if(~rstn) begin
                    lkp_ack_valid <= 1'b0;
                    lkp_ack       <= 'd0;
                    req_lidx      <= 'd0;
                end
                else begin
                    if(bank_req_valid_i & req_is_lkp) begin
                        lkp_ack_valid               <= 1'b1                 ;
                        req_lidx                    <= req.lidx             ;
                        lkp_ack.hit                 <= tag_hit_i            ;
                        lkp_ack.ack.idx             <= {4'd0, req.lkp.req.idx}      ;
                        lkp_ack.ack.lvl             <= 3'(BANK_TYPE)        ;
                        lkp_ack.ack.prefetched      <= tag_i.prefetched     ;
                        lkp_ack.ack.addr            <= tag_i.addr           ;
                        lkp_ack.ack.gscid           <= tag_i.gscid          ;
//                        lkp_ack.ack.pscid           <= tag_i.pscid                      ;
//                        lkp_ack.ack.sxl             <= tag_i.sxl                        ;
                        lkp_ack.ack.N               <= 'd0                  ;
                        lkp_ack.ack.PBMT            <= dram_rdata_muxed.PBMT;
                        lkp_ack.ack.D               <= dram_rdata_muxed.D   ;
                        lkp_ack.ack.A               <= dram_rdata_muxed.A   ;
                        lkp_ack.ack.PPN             <= dram_rdata_muxed.PPN ;
                        lkp_ack.ack.PERM            <= dram_rdata_muxed.PERM;
                        lkp_ack.ack.V               <= dram_rdata_muxed.V   ;
                    end
                    else begin
                        lkp_ack_valid                 <= 1'b0;
                    end
                end
            end
        end
        else begin : s1ptc_lkp_ack_gen
            always@(posedge clk or negedge rstn) begin
                if(~rstn) begin
                    lkp_ack_valid <= 1'b0;
                    lkp_ack       <= 'd0;
                    req_lidx      <= 'd0;
                end
                else begin
                    if(bank_req_valid_i & req_is_lkp) begin
                        lkp_ack_valid               <= 1'b1                 ;
                        req_lidx                    <= req.lidx             ;
                        lkp_ack.hit                 <= tag_hit_i            ;
                        lkp_ack.ack.idx             <= {4'd0, req.lkp.req.idx}      ;
                        lkp_ack.ack.lvl             <= 3'(BANK_TYPE)        ;
                        lkp_ack.ack.prefetched      <= tag_i.prefetched     ;
                        lkp_ack.ack.addr            <= tag_i.addr           ;
                        lkp_ack.ack.gv              <= tag_i.gv             ;
                        lkp_ack.ack.gscid           <= tag_i.gscid          ;
                        lkp_ack.ack.pscid           <= tag_i.pscid          ;
                        lkp_ack.ack.sxl             <= tag_i.sxl            ;
                        lkp_ack.ack.N               <= 'd0                  ;
                        lkp_ack.ack.PBMT            <= dram_rdata_muxed.PBMT;
                        lkp_ack.ack.D               <= dram_rdata_muxed.D   ;
                        lkp_ack.ack.A               <= dram_rdata_muxed.A   ;
                        lkp_ack.ack.PPN             <= dram_rdata_muxed.PPN ;
                        lkp_ack.ack.PERM            <= dram_rdata_muxed.PERM;
                        lkp_ack.ack.V               <= dram_rdata_muxed.V   ;
                    end
                    else begin
                        lkp_ack_valid                 <= 1'b0;
                    end
                end
            end
        end
    end
endgenerate

genvar la;
generate
    for(la=0; la<CABIN_LKP_NUM; la++) begin : lkp_ack_dmux_gen
        assign lkp_ack_valid_o[la] = req_lidx[la] & lkp_ack_valid;
        assign lkp_ack_o[la]       = lkp_ack;
    end
endgenerate


//=== UPD ACK
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            upd_ack_valid <= 1'b0;
            upd_ack       <= 'd0;
            req_uidx      <= 'd0;
        end
        else begin
            if(bank_req_valid_i & req_is_upd) begin
                upd_ack_valid <= 1'b1;
                req_uidx      <= req.uidx;
                upd_ack.ack   <= 'd0;
            end
            else begin
                upd_ack_valid <= 1'b0;
            end
        end
    end

genvar ua;
generate
    for(ua=0; ua<CABIN_UPD_NUM; ua++) begin : upd_ack_dmux_gen
        assign upd_ack_valid_o[ua] = req_uidx[ua] & upd_ack_valid;
        assign upd_ack_o[ua]       = upd_ack;
    end
endgenerate


//=== INV ACK
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            inv_ack_valid <= 1'b0;
            inv_ack       <= 'd0;
            req_iidx      <= 'd0;
        end
        else begin
            if(bank_req_valid_i & req_is_inv) begin
                inv_ack_valid <= 1'b1;
                req_iidx      <= req.iidx;
                inv_ack.ack   <= 'd0;
            end
            else begin
                inv_ack_valid <= 1'b0;
            end
        end
    end

genvar ia;
generate
    for(ia=0; ia<CABIN_INV_NUM; ia++) begin : inv_ack_dmux_gen
        assign inv_ack_valid_o[ia] = req_iidx[ia] & inv_ack_valid;
        assign inv_ack_o[ia]       = inv_ack;
    end
endgenerate





endmodule
