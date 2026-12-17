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

module iommu_acd_mtlb_bank_ack3 #(
    parameter   BANK_TYPE                           = 2'b00,    // 00:4K  01:2M  10:1G  11:512G
    parameter type          BANK_REQ_TYPE                       = iommu_acd_pkg::bank_req_t,
    parameter type          INVALID_REQ_TYPE                    = iommu_acd_pkg::INVALID_REQ_TYPE,
    parameter type          LOOKUP_REQ_TYPE                     = iommu_acd_pkg::lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE                     = iommu_acd_pkg::lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE                     = iommu_acd_pkg::update_req_t,
    parameter type          BANK_LKP_REQ_TYPE                   = iommu_acd_pkg::bank_lkp_req_t,
    parameter type          BANK_LKP_ACK_TYPE                   = iommu_acd_pkg::bank_lkp_ack_t,
    parameter type          BANK_UPD_REQ_TYPE                   = iommu_acd_pkg::bank_upd_req_t,
    parameter type          BANK_UPD_ACK_TYPE                   = iommu_acd_pkg::bank_upd_ack_t,
    parameter type          BANK_INV_REQ_TYPE                   = iommu_acd_pkg::bank_inv_req_t,
    parameter type          BANK_INV_ACK_TYPE                   = iommu_acd_pkg::bank_inv_ack_t,
    parameter   CABIN_LKP_IDX_WIDTH                 = iommu_acd_pkg::CABIN_LKP_IDX_WIDTH,
    parameter   CABIN_UPD_IDX_WIDTH                 = iommu_acd_pkg::CABIN_UPD_IDX_WIDTH,
    parameter   CABIN_INV_IDX_WIDTH                 = iommu_acd_pkg::CABIN_INV_IDX_WIDTH,
    parameter   BANK_IDX_WIDTH                      = iommu_acd_pkg::MAX_BANK_IDX_WIDTH,
    parameter   BANK_SET_IDX_WIDTH                  = iommu_acd_pkg::MAX_BANK_SET_IDX_WIDTH,
    parameter   BANK_WAY_IDX_WIDTH                  = iommu_acd_pkg::MAX_BANK_WAY_IDX_WIDTH,
    parameter   CABIN_LKP_NUM                       = 2**CABIN_LKP_IDX_WIDTH,
    parameter   CABIN_UPD_NUM                       = 2**CABIN_UPD_IDX_WIDTH,
    parameter   CABIN_INV_NUM                       = 2**CABIN_INV_IDX_WIDTH,
    parameter   BANK_NUM                            = 2**BANK_IDX_WIDTH,
    parameter   BANK_SET_NUM                        = 2**BANK_SET_IDX_WIDTH,
    parameter   BANK_WAY_NUM                        = 2**BANK_WAY_IDX_WIDTH,
    parameter type          MTLB_TAG_TYPE                       = iommu_acd_pkg::mtlb_tag_t,
    parameter type          MTLB_ITAG_TYPE                      = iommu_acd_pkg::mtlb_itag_t,
    parameter type          MTLB_UTAG_TYPE                      = iommu_acd_pkg::mtlb_utag_t,
    parameter type          MTLB_DAT_TYPE                       = iommu_acd_pkg::mtlb_dat_t,
    parameter   SPARE_PARAM                         = 0
)(                                                              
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

    logic [CABIN_LKP_NUM-1:0]                                    req_lidx;
    logic [CABIN_UPD_NUM-1:0]                                    req_uidx;
    logic [CABIN_INV_NUM-1:0]                                    req_iidx;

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

    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            lkp_ack_valid <= 1'b0;
            lkp_ack       <= 'd0;
            req_lidx      <= 'd0;
        end
        else begin
            if(bank_req_valid_i & req_is_lkp) begin
                lkp_ack_valid               <= 1'b1;
                req_lidx                    <= req.lidx;
                lkp_ack.hit                 <= tag_hit_i;
                lkp_ack.ack.idx             <= req.lkp.req.idx;
                lkp_ack.ack.is_translated   <= tag_i.is_translated;
                lkp_ack.ack.process_id_valid<= tag_i.process_id_valid;
                lkp_ack.ack.PBMT            <= dram_rdata_muxed.PBMT;
                lkp_ack.ack.GPPN            <= itag_i.GPPN;
                lkp_ack.ack.ENATS           <= dram_rdata_muxed.ENATS;
                lkp_ack.ack.T2GPA           <= dram_rdata_muxed.T2GPA;
                lkp_ack.ack.DTF             <= dram_rdata_muxed.DTF;
                lkp_ack.ack.PDTV            <= dram_rdata_muxed.PDTV;
                lkp_ack.ack.DPE             <= dram_rdata_muxed.DPE;
                lkp_ack.ack.SXL             <= tag_i.SXL;
                lkp_ack.ack.ENS             <= dram_rdata_muxed.ENS;
                lkp_ack.ack.SUM             <= dram_rdata_muxed.SUM;
                lkp_ack.ack.S1_D            <= dram_rdata_muxed.S1_D;
                lkp_ack.ack.S2_D            <= dram_rdata_muxed.S2_D;
                lkp_ack.ack.SADE            <= dram_rdata_muxed.SADE;
                lkp_ack.ack.GADE            <= dram_rdata_muxed.GADE;
                lkp_ack.ack.N               <= tag_i.N;
                lkp_ack.ack.S1_PERM         <= dram_rdata_muxed.S1_PERM;
                lkp_ack.ack.S2_PERM         <= dram_rdata_muxed.S2_PERM;
                lkp_ack.ack.S1SIZE          <= tag_i.S1SIZE;
                lkp_ack.ack.S2SIZE          <= tag_i.S2SIZE;
                lkp_ack.ack.S1MODE          <= tag_i.S1MODE;
                lkp_ack.ack.S2MODE          <= tag_i.S2MODE;
                lkp_ack.ack.PDTMODE         <= dram_rdata_muxed.PDTMODE;
                lkp_ack.ack.PSCID           <= itag_i.PSCID;
                lkp_ack.ack.GSCID           <= itag_i.GSCID;
                lkp_ack.ack.PPN             <= dram_rdata_muxed.PPN;
                lkp_ack.ack.process_id      <= tag_i.process_id;
                lkp_ack.ack.device_id       <= tag_i.device_id;
                lkp_ack.ack.va              <= tag_i.va;
            end
            else begin
                lkp_ack_valid               <= 1'b0;
            end
        end
    end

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
