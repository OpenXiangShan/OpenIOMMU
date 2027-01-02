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

module iommu_atd_ptc_mtlb_bank_wr2 #(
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
    // REQ PIPE OUT
    output logic                                                bank_req_valid_o,
    input  logic                                                bank_req_ready_i,
    output BANK_REQ_TYPE                                        bank_req_o,
    // TAG INPUT
    input  logic [BANK_WAY_NUM-1:0]                             tag_valid_i,
    input  logic [BANK_WAY_NUM-1:0]                             tag_hit_i,
    input  MTLB_TAG_TYPE  [BANK_WAY_NUM-1:0]                    tag_i,
    input  MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                    itag_i,
    input  MTLB_UTAG_TYPE                                       utag_i,
    input  logic [BANK_WAY_NUM-1:0] [1:0]                       err_i,
    // TAG PIPE OUT for LKP_ACK
    output logic                                                tag_valid_o,
    output logic                                                tag_hit_o,
    output MTLB_TAG_TYPE                                        tag_o,
    output MTLB_ITAG_TYPE                                       itag_o,
    // TAG_RAM
    output logic [BANK_WAY_NUM-1:0]                             tram_cs_o,
    output logic [BANK_WAY_NUM-1:0]                             tram_wr_o,
    output logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]    tram_addr_o,
    output MTLB_TAG_TYPE [BANK_WAY_NUM-1:0]                     tram_wdata_o,
    output logic [BANK_WAY_NUM-1:0]                             iram_cs_o,
    output logic [BANK_WAY_NUM-1:0]                             iram_wr_o,
    output logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]    iram_addr_o,
    output MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                    iram_wdata_o,
    output logic                                                uram_cs_o,
    output logic                                                uram_wr_o,
    output logic [BANK_SET_IDX_WIDTH-1:0]                       uram_addr_o,
    output MTLB_UTAG_TYPE                                       uram_wdata_o,
    // DATA_RAM
    output logic [BANK_WAY_NUM-1:0]                             dram_cs_o,
    output logic [BANK_WAY_NUM-1:0]                             dram_wr_o,
    output logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]    dram_addr_o,
    output MTLB_DAT_TYPE [BANK_WAY_NUM-1:0]                     dram_wdata_o,
    //
    input  logic                                                spare_in
);
//=== Declare ===
    logic                                                       req_is_lkp, req_is_upd, req_is_inv;

    logic                                                       req_valid;
    logic                                                       req_ready;
    BANK_REQ_TYPE                                               req;
    logic [BANK_WAY_NUM-2:0]                                    req_plru_list;

    logic [BANK_WAY_NUM-1:0]                                    tag_valid;
    logic [BANK_WAY_NUM-1:0]                                    tag_hit;
    MTLB_TAG_TYPE  [BANK_WAY_NUM-1:0]                           tag;
    MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                           itag;
    MTLB_UTAG_TYPE                                              utag;

    logic                                                       req_do;
    logic [BANK_WAY_NUM-1:0]                                    upd_sel;
    logic [BANK_WAY_NUM-1:0]                                    plru_sel;
    logic [BANK_WAY_NUM-2:0]                                    plru_list;
    logic [$bits(MTLB_UTAG_TYPE):0]                             plru_list_maxwidth;
    logic [BANK_WAY_NUM-1:0]                                    plru_tag_hit;

    logic [BANK_WAY_NUM-1:0]                                    lkp_dram_cs_muxed;

    logic                                                       tag_valid_muxed;
    logic                                                       tag_hit_muxed;
    MTLB_TAG_TYPE                                               tag_muxed;
    MTLB_ITAG_TYPE                                              itag_muxed;

    logic                                                       do_ram_write;
    logic                                                       do_ram_write_cnt;
    logic                                                       do_ram_read;
    logic                                                       do_ram_read_cnt;

    logic [BANK_WAY_NUM-1:0]                                    upd_do_write_upd_sel_ff;
    logic [BANK_WAY_NUM-2:0]                                    upd_do_write_plru_list_ff;
    logic [BANK_SET_IDX_WIDTH-1:0]                              upd_do_write_set_idx_ff;
    logic                                                       upd_do_write_ff;

    logic [BANK_WAY_NUM-1:0]                                    inv_tag_hit;
    logic [BANK_WAY_NUM-1:0]                                    prefetched_tag_hit;

    MTLB_DAT_TYPE                                               dram_wdat_int;

    logic [BANK_WAY_NUM-1:0]                                    any_ecc_err;
    logic                                                       do_ram_write_upd;

    MTLB_TAG_TYPE [BANK_WAY_NUM-1:0]                            lkp_tram_wdata_int;
    MTLB_TAG_TYPE [BANK_WAY_NUM-1:0]                            upd_tram_wdata_int;

//=== MainCode ===
//=== req decode
    assign req_valid        = bank_req_valid_i;
    assign req              = bank_req_i;
    //assign bank_req_ready_o = req_ready;
    assign req_ready        = bank_req_ready_i;

    assign req_is_lkp       = req.typ==3'b001;
    assign req_is_upd       = req.typ==3'b010;
    assign req_is_inv       = req.typ==3'b100;

    assign req_do           = req_valid & req_ready;

    assign req_plru_list    = (upd_do_write_ff & (upd_do_write_set_idx_ff==req.upd.bank_set_idx[BANK_SET_IDX_WIDTH-1:0])) ? upd_do_write_plru_list_ff :
                                                                                                                            utag_i.plru_list[BANK_WAY_NUM-2:0];

    assign tag_valid        = tag_valid_i;
    assign tag_hit          = tag_hit_i;
    assign tag              = tag_i;
    assign itag             = itag_i;
    assign utag             = utag_i;

genvar ith;
generate
    for(ith=0; ith<BANK_WAY_NUM; ith++) begin : real_tag_hit_when_inv_gen
        assign inv_tag_hit[ith] = tag_hit[ith] & tag[ith].valid;
    end
endgenerate

genvar ecc;
generate
    for(ecc=0; ecc<BANK_WAY_NUM; ecc++) begin
        assign any_ecc_err[ecc] = |err_i[ecc];
    end
endgenerate

genvar pth;
generate
    for(pth=0; pth<BANK_WAY_NUM; pth++) begin : real_tag_hit_with_pretfetced
        assign prefetched_tag_hit[pth] = tag_hit[pth] & tag[pth].prefetched;
    end
endgenerate

    assign do_ram_write     = (req_do & req_is_inv & |inv_tag_hit       ) | // INV&hit
                              (req_do & req_is_upd & ~(|tag_hit)        ) | // UPF&!hit
                              (req_do & req_is_lkp & |prefetched_tag_hit) | // LKP&hit&is_prefetched
                              (req_do & (any_ecc_err!='d0));                // ecc err

    assign do_ram_write_upd =  req_do & req_is_upd & ~(|tag_hit);           // when req_is_upd, any_ecc_err[req.upd.bank_set_idx[BANK_SET_IDX_WIDTH-1:0]] may 1
                                                                            // means the entry use to store this new upd is broken
                                                                            // still store this new upd to this entry

    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            do_ram_write_cnt <= 1'b0;
        else if(do_ram_write)
            do_ram_write_cnt <= do_ram_write_cnt + 'd1;
    end

    assign do_ram_read      = req_do & req_is_lkp & |tag_hit;
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            do_ram_read_cnt <= 1'b0;
        else if(do_ram_read)
            do_ram_read_cnt <= do_ram_read_cnt + 'd1;
    end

    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            upd_do_write_upd_sel_ff   <= 'd0;
            upd_do_write_plru_list_ff <= 'd0;
            upd_do_write_set_idx_ff   <= 'd0;
            upd_do_write_ff           <= 'b0;
        end
        else begin
            if(~req_valid | (req_do & ~req_is_upd)) begin
                upd_do_write_ff <= 1'b0;
            end
            else if(do_ram_write_upd & ~do_ram_write_cnt) begin   // if the previous is upd, store the plru for the upd immediately after this req
                upd_do_write_ff           <= 1'b1;
                upd_do_write_set_idx_ff   <= req.upd.bank_set_idx[BANK_SET_IDX_WIDTH-1:0];
                upd_do_write_plru_list_ff <= plru_list;
                upd_do_write_upd_sel_ff   <= upd_sel;
            end
        end
    end



//=== TAG RAM
    assign tram_cs_o = (req_do & req_is_lkp) ? ((do_ram_write & ~do_ram_write_cnt) ? {~prefetched_tag_hit & ~any_ecc_err}   :   // wr prefetech_hit or err_entries
                                                                                     {BANK_WAY_NUM{1'b1}}
                                                )                                                                               :
                       (req_do & req_is_inv) ? ((do_ram_write & ~do_ram_write_cnt) ? {~inv_tag_hit & ~any_ecc_err}          :   // wr inv_hit or err_entries
                                                                                     {BANK_WAY_NUM{1'b1}}
                                                )                                                                               :
                       (req_do & req_is_upd) ? ((do_ram_write & ~do_ram_write_cnt) ? {~upd_sel & ~any_ecc_err}              :   // wr upd_sel or err_entries
                                                                                     {BANK_WAY_NUM{1'b1}}
                                                )                                                                               :
                                               {BANK_WAY_NUM{1'b1}} ;

    assign tram_wr_o = 'd0;/*(req_do & req_is_lkp) ? ((do_ram_write & ~do_ram_write_cnt) ? {BANK_WAY_NUM{1'b0}}   :                   // wr prefetch_hit or err_entries
                                                                                     {BANK_WAY_NUM{1'b1}}
                                                )                                                                :
                       (req_do & req_is_inv) ? ((do_ram_write & ~do_ram_write_cnt) ? {BANK_WAY_NUM{1'b0}}   :                   // wr inv_hit or err_entries
                                                                                     {BANK_WAY_NUM{1'b1}}
                                                )                                                                :
                       (req_do & req_is_upd) ? ((do_ram_write & ~do_ram_write_cnt) ? {BANK_WAY_NUM{1'b0}}   :                   // wr upd_sel or err_entries
                                                                                     {BANK_WAY_NUM{1'b1}}
                                                )                                                                :
                                               {BANK_WAY_NUM{1'b1}} ;*/

genvar t0;
generate
    for(t0=0; t0<BANK_WAY_NUM; t0++) begin : tram_wdata_gen
        if(CACHE_TYPE=='d0) begin : s2ptc_tram_wdata_gen
            always@(*) begin
                lkp_tram_wdata_int[t0].valid        = tag[t0].valid;                // valid
                lkp_tram_wdata_int[t0].prefetched   = 1'b0;                         // prefetched
                lkp_tram_wdata_int[t0].addr         = tag[t0].addr;                 // addr
                lkp_tram_wdata_int[t0].gscid        = tag[t0].gscid;                // gscid
                lkp_tram_wdata_int[t0].g            = tag[t0].g;                    // g
                lkp_tram_wdata_int[t0].n            = tag[t0].n;                    // n
                lkp_tram_wdata_int[t0].leaf         = tag[t0].leaf;                 // leaf
                lkp_tram_wdata_int[t0].lvl          = {BANK_TYPE=='d0 ? tag[t0].lvl : 3'(BANK_TYPE)};  // lvl

                upd_tram_wdata_int[t0].valid        = 1'b1;                          // valid
                upd_tram_wdata_int[t0].prefetched   = req.upd.req.prefetched;        // prefetched
                upd_tram_wdata_int[t0].addr         = req.upd.req.addr;              // addr
                upd_tram_wdata_int[t0].gscid        = req.upd.req.gscid;             // gscid
                upd_tram_wdata_int[t0].g            = req.upd.req.PERM[4];           // g
                upd_tram_wdata_int[t0].n            = req.upd.req.N;                 // n
                upd_tram_wdata_int[t0].leaf         = (req.upd.req.PERM[2] | req.upd.req.PERM[0]);   // leaf
                upd_tram_wdata_int[t0].lvl          = {BANK_TYPE=='d0 ? req.upd.req.lvl : 3'(BANK_TYPE)}; // lvl

            end
        end
        else begin : s1ptc_tram_wdata_gen
            always@(*) begin
                lkp_tram_wdata_int[t0].valid        = tag[t0].valid;                // valid
                lkp_tram_wdata_int[t0].prefetched   = 1'b0;                         // prefetched
                lkp_tram_wdata_int[t0].addr         = tag[t0].addr;                 // addr
                lkp_tram_wdata_int[t0].gv           = tag[t0].gv;                   // gv
                lkp_tram_wdata_int[t0].gscid        = tag[t0].gscid;                // gscid
                lkp_tram_wdata_int[t0].g            = tag[t0].g;                    // g
                lkp_tram_wdata_int[t0].n            = tag[t0].n;                    // n
                lkp_tram_wdata_int[t0].leaf         = tag[t0].leaf;                 // leaf
                lkp_tram_wdata_int[t0].pscid        = tag[t0].pscid;                // pscid
                lkp_tram_wdata_int[t0].sxl          = tag[t0].sxl;
                lkp_tram_wdata_int[t0].lvl          = {BANK_TYPE=='d0 ? tag[t0].lvl : 3'(BANK_TYPE)};  // lvl

                upd_tram_wdata_int[t0].valid        = 1'b1;                          // valid
                upd_tram_wdata_int[t0].prefetched   = req.upd.req.prefetched;        // prefetched
                upd_tram_wdata_int[t0].addr         = req.upd.req.addr;              // addr
                upd_tram_wdata_int[t0].gv           = req.upd.req.gv;
                upd_tram_wdata_int[t0].gscid        = req.upd.req.gscid;             // gscid
                upd_tram_wdata_int[t0].g            = req.upd.req.PERM[4];           // g
                upd_tram_wdata_int[t0].n            = req.upd.req.N;                 // n
                upd_tram_wdata_int[t0].leaf         = (req.upd.req.PERM[2] | req.upd.req.PERM[0]);   // leaf
                upd_tram_wdata_int[t0].pscid        = req.upd.req.pscid;
                upd_tram_wdata_int[t0].sxl          = req.upd.req.sxl;
                upd_tram_wdata_int[t0].lvl          = {BANK_TYPE=='d0 ? req.upd.req.lvl : 3'(BANK_TYPE)}; // lvl
            end
        end
    end
endgenerate

genvar t;
generate
    for(t=0; t<BANK_WAY_NUM; t++) begin : tram_addr_wdata_gen
        assign tram_addr_o[t] = (req_do & req_is_lkp) ? req.lkp.bank_set_idx[BANK_SET_IDX_WIDTH-1:0]    :  // wr prefetch_hir or err_entries
                                (req_do & req_is_inv) ? req.inv.bank_set_idx[BANK_SET_IDX_WIDTH-1:0]    :  // wr inv_hit or err_entries
                                (req_do & req_is_upd) ? req.upd.bank_set_idx[BANK_SET_IDX_WIDTH-1:0]    :  // wr upd_sel or err_entries
                                                        'd0;

        if(CACHE_TYPE==0) begin : s2ptc_tram_wdata_gen
            assign tram_wdata_o[t]= (req_do & req_is_lkp) ? {
                                                                any_ecc_err[t] ? 'd0 :                                          // wr err_entries
                                                                                 lkp_tram_wdata_int[t]
//                                                                                 {tag[t].valid,              // valid
//                                                                                  1'b0,                      // prefetched
//                                                                                  tag[t].addr,               // addr
//                                                                                  tag[t].gscid,              // gscid
//                                                                                  tag[t].g,                  // g
//                                                                                  tag[t].n,                  // n
//                                                                                  tag[t].leaf,               // leaf
//                                                                                  {BANK_TYPE=='d0 ? tag[t].lvl : 3'(BANK_TYPE)}  // lvl
//                                                                                 }
                                                            }                                           :
                                    (req_do & req_is_inv) ? 'd0                                         :                       // wr inv_hit or err_entries
                                    (req_do & req_is_upd) ? {
                                                                upd_sel[t] ?     upd_tram_wdata_int[t] ://{1'b1,                      // valid
                                                                                 // req.upd.req.prefetched,    // prefetched
                                                                                 // req.upd.req.addr,          // addr
                                                                                 // req.upd.req.gscid,         // gscid
                                                                                 // req.upd.req.PERM[4],       // g
                                                                                 // req.upd.req.N,             // n
                                                                                 // (req.upd.req.PERM[2] | req.upd.req.PERM[0]),   // leaf
                                                                                 // {BANK_TYPE=='d0 ? req.upd.req.lvl : 3'(BANK_TYPE)} // lvl
                                                                                 //} :
                                                                                 'd0                                            // wr err(without upd_sel valid) entries
                                                            }                                           :
                                                            'd0 ;
        end
        else begin : s1ptc_tram_wdata_gen
            assign tram_wdata_o[t]= (req_do & req_is_lkp) ? {
                                                                any_ecc_err[t] ? 'd0 :                                          // wr err_entries
                                                                                 lkp_tram_wdata_int[t]
//                                                                                 {tag[t].valid,              // valid
//                                                                                  1'b0,                      // prefetched
//                                                                                  tag[t].addr,               // addr
//                                                                                  tag[t].gscid,              // gscid
//                                                                                  tag[t].g,                  // g
//                                                                                  tag[t].n,                  // n
//                                                                                  tag[t].leaf,               // leaf
//                                                                                  tag[t].pscid,              // pscid
//                                                                                  tag[t].sxl,                // sxl
//                                                                                  {BANK_TYPE=='d0 ? tag[t].lvl : 3'(BANK_TYPE)}  // lvl
//                                                                                 }
                                                            }                                           :
                                    (req_do & req_is_inv) ? 'd0                                         :                       // wr inv_hit or err_entries
                                    (req_do & req_is_upd) ? {
                                                                upd_sel[t] ?     upd_tram_wdata_int[t] ://{1'b1,                      // valid
                                                                                 // req.upd.req.prefetched,    // prefetched
                                                                                 // req.upd.req.addr,          // addr
                                                                                 // req.upd.req.gscid,         // gscid
                                                                                 // req.upd.req.PERM[4],       // g
                                                                                 // req.upd.req.N,             // n
                                                                                 // (req.upd.req.PERM[2] | req.upd.req.PERM[0]),   // leaf
                                                                                 // req.upd.req.pscid,         // pscid
                                                                                 // req.upd.req.sxl,           // sxl
                                                                                 // {BANK_TYPE=='d0 ? req.upd.req.lvl : 3'(BANK_TYPE)} // lvl
                                                                                 //} :
                                                                                 'd0                                            // wr err(without upd_sel valid) entries

                                                            }                                           :
                                                            'd0 ;
        end
    end
endgenerate

//=== ITAG RAM
    assign iram_cs_o = (req_do & req_is_lkp) ? ((do_ram_write & ~do_ram_write_cnt) ? ~any_ecc_err                   :           // wr err_entries
                                                                                     {BANK_WAY_NUM{1'b1}}
                                                )                                                                        :
                       (req_do & req_is_inv) ? ((do_ram_write & ~do_ram_write_cnt) ? {inv_tag_hit & ~any_ecc_err}   :           // wr inv_hit or err_entries
                                                                                     {BANK_WAY_NUM{1'b1}}
                                                )                                                                        :
                       (req_do & req_is_upd) ? ((do_ram_write & ~do_ram_write_cnt) ? {~upd_sel    & ~any_ecc_err}   :           // wr upd_sel or err_entries
                                                                                     {BANK_WAY_NUM{1'b1}}
                                                )                                                                        :
                                               {BANK_WAY_NUM{1'b1}} ;

    assign iram_wr_o = 'd0;/*(req_do & req_is_lkp) ? {BANK_WAY_NUM{1'b1}}                                         :   // nop
                       (req_do & req_is_inv) ? {BANK_WAY_NUM{1'b1}}                                         :   // nop
                       (req_do & req_is_upd) ? ((do_ram_write & ~do_ram_write_cnt) ? {BANK_WAY_NUM{1'b0}}:
                                                                                     {BANK_WAY_NUM{1'b1}}
                                               )                                                            :   // wr
                                               {BANK_WAY_NUM{1'b1}} ;*/

genvar i;
generate
    for(i=0; i<BANK_WAY_NUM; i++) begin : iram_addr_wdata_gen
        assign iram_addr_o[i] = (req_do & req_is_lkp) ? req.lkp.bank_set_idx[BANK_SET_IDX_WIDTH-1:0]    :   // wr err_entries
                                (req_do & req_is_inv) ? req.inv.bank_set_idx[BANK_SET_IDX_WIDTH-1:0]    :   // wr inv_hit or err_entries
                                (req_do & req_is_upd) ? req.upd.bank_set_idx[BANK_SET_IDX_WIDTH-1:0]    :   // wr upd_sel or err_entries
                                                        'd0;

        assign iram_wdata_o[i]= (req_do & req_is_lkp) ? 'd0                                             :   // wr err_entries
                                (req_do & req_is_inv) ? 'd0                                             :   // wr inv_hit or err_entries
                                (req_do & req_is_upd) ? {                                                   // no itag now, so always write 0
                                                            upd_sel[i] ? 'd0 :
                                                                         'd0
                                                        }                                               :
                                                        'd0;
    end
endgenerate

//=== UTAG RAM
    assign uram_cs_o = (req_do & req_is_lkp) ? {BANK_WAY_NUM{1'b1}}                             :   // nop  // by now, lookup hit will not update plru, as the hitted entry will updated to MicroTLB
                       (req_do & req_is_inv) ? {BANK_WAY_NUM{1'b1}}                             :   // nop
                       (req_do & req_is_upd) ? ((do_ram_write & ~do_ram_write_cnt) ? 1'b0       :
                                                                {BANK_WAY_NUM{1'b1}}
                                               )                                                :   // wr
                                               {BANK_WAY_NUM{1'b1}} ;

    assign uram_wr_o = (req_do & req_is_lkp) ? {BANK_WAY_NUM{1'b1}} :   // nop
                       (req_do & req_is_inv) ? {BANK_WAY_NUM{1'b1}} :   // nop
                       (req_do & req_is_upd) ? ((do_ram_write & ~do_ram_write_cnt) ? 1'b0       :
                                                                {BANK_WAY_NUM{1'b1}}
                                               )                                                :   // wr
                                               {BANK_WAY_NUM{1'b1}} ;

    assign uram_addr_o = (req_do & req_is_lkp) ? 'd0                                          :  // nop
                         (req_do & req_is_inv) ? 'd0                                          :  // nop
                         (req_do & req_is_upd) ? req.upd.bank_set_idx[BANK_SET_IDX_WIDTH-1:0] :  // wr
                                                 'd0;

    assign plru_list_maxwidth = {($bits(MTLB_UTAG_TYPE)-BANK_WAY_NUM+2)'(0), plru_list};
    assign uram_wdata_o= (req_do & req_is_lkp) ? 'd0                                          :  // nop
                         (req_do & req_is_inv) ? 'd0                                          :  // nop
                         (req_do & req_is_upd) ? plru_list_maxwidth[$bits(MTLB_UTAG_TYPE)-1:0]:  // wr
                                                 'd0;

//=== DATA RAM
    always@(*) begin
        lkp_dram_cs_muxed = 'd0;
        for(int unsigned ld=0; ld<BANK_WAY_NUM; ld++) begin
            if(tag_hit[ld])
                lkp_dram_cs_muxed = {{(BANK_WAY_NUM-1){1'b0}}, 1'b1} << ld;
        end
    end
    assign dram_cs_o = (req_do & req_is_lkp) ? ((do_ram_read & ~do_ram_read_cnt)    ? {~lkp_dram_cs_muxed & ~any_ecc_err}   :       // rd tag_hit ane wr err_entries
                                                (do_ram_write & ~do_ram_write_cnt)  ? ~any_ecc_err                          :
                                                                                      {BANK_WAY_NUM{1'b1}}
                                                )                                                                               :
                       (req_do & req_is_inv) ? ((do_ram_write & ~do_ram_write_cnt)  ? {~inv_tag_hit & ~any_ecc_err}         :       // wr inv_hit or err_entries
                                                                                      {BANK_WAY_NUM{1'b1}}
                                                )                                                                               :
                       (req_do & req_is_upd) ? ((do_ram_write & ~do_ram_write_cnt)  ? {~upd_sel & ~any_ecc_err}             :       // wr upd_sel or err_entries
                                                                                      {BANK_WAY_NUM{1'b1}}
                                                )                                                                               :
                                               {BANK_WAY_NUM{1'b1}} ;

    assign dram_wr_o = (req_do & req_is_lkp) ? (lkp_dram_cs_muxed | ~any_ecc_err)   :   // rd tag_hit and wr err_entries
                       (req_do & req_is_inv) ? {~inv_tag_hit & ~any_ecc_err}        :   // wr inv_hit or err_entries
                       (req_do & req_is_upd) ? {~upd_sel & ~any_ecc_err}            :   // wr upd_sel or err_entries
                                               {BANK_WAY_NUM{1'b1}} ;

generate
    if(BANK_TYPE=='d0) begin : s2ptc_dram_wdata_gen
        always@(*) begin
            dram_wdat_int.N     = req.upd.req.N;
            dram_wdat_int.PBMT  = req.upd.req.PBMT;
            dram_wdat_int.D     = req.upd.req.D;
            dram_wdat_int.A     = req.upd.req.A;
            dram_wdat_int.PPN   = req.upd.req.PPN;
            dram_wdat_int.PERM  = req.upd.req.PERM;
            dram_wdat_int.V     = req.upd.req.V;
        end
    end
    else begin : s1ptc_dram_wdata_gen
        always@(*) begin
            dram_wdat_int.PBMT  = req.upd.req.PBMT;
            dram_wdat_int.D     = req.upd.req.D;
            dram_wdat_int.A     = req.upd.req.A;
            dram_wdat_int.PPN   = req.upd.req.PPN;
            dram_wdat_int.PERM  = req.upd.req.PERM;
            dram_wdat_int.V     = req.upd.req.V;
        end
    end
endgenerate

genvar d;
generate
    for(d=0; d<BANK_WAY_NUM; d++) begin : dram_addr_wdata_gen
        assign dram_addr_o[d] = (req_do & req_is_lkp) ? req.lkp.bank_set_idx[BANK_SET_IDX_WIDTH-1:0]    :  // rd tag_hit and wr err_entries
                                (req_do & req_is_inv) ? req.inv.bank_set_idx[BANK_SET_IDX_WIDTH-1:0]    :  // wr inv_hit or err_entries
                                (req_do & req_is_upd) ? req.upd.bank_set_idx[BANK_SET_IDX_WIDTH-1:0]    :  // wr upd_sel or err_entries
                                                        'd0;

        assign dram_wdata_o[d]= (req_do & req_is_lkp) ? 'd0                                             :  // wr err_entries with 0
                                (req_do & req_is_inv) ? 'd0                                             :  // same as above
                                (req_do & req_is_upd) ? {upd_sel[d] ? dram_wdat_int : 'd0}              :  // wr upd_sel with upd, wr err entry with 0
                                                        'd0;
    end
endgenerate


//=== req pipe out
//                        UPD/INV_HIT            LKP_HIT                 NA                LKP_HIT&ERR
//                 __    __    __    __    __    __    __    __    __    __    __    __    __    __    __    __    __    __
// clk          __|  |__|  |__|  |__|  |__|  |__|  |__|  |__|  |__|  |__|  |__|  |__|  |__|  |__|  |__|  |__|  |__|  |__|
//                       ___________             ___________             _____             ___________
// bank_req_valid_i ____|           |___________|           |___________|     |___________|           |____________________
//                   ......................................................................................................
// bank_req_ready_i :
//                       ___________             ___________             _____             ___________
// req_do           ____|           |___________|           |__________ |     |___________|           |____________________
//                       ___________                                                       ___________
// do_ram_write     ____|           |_____________________________________________________|           |____________________
//                             _____                                                             _____
// do_ram_write_cnt __________|     |___________________________________________________________|     |____________________
//                                               ___________                               ___________
// do_ram_read      ____________________________|           |_____________________________|           |____________________
//                                                     _____                                     _____
// do_ram_read_cnt  __________________________________|     |___________________________________|     |____________________
//                             _____                   _____                                     _____
// bank_req_valid_o __________/     \_________________/     \___________________________________/     \____________________
//                  ..........       ...........       ...................................       ..........................
// bank_req_ready_o           \_____/           \_____/                                   \ ____/
//
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            bank_req_valid_o <= 1'b0;
            bank_req_o       <= 'd0;
        end
        else begin
            if(bank_req_valid_o & ~bank_req_ready_i)
                bank_req_valid_o <= 1'b1;
            else begin
                if(req_do & ~(
                                (do_ram_write & do_ram_write_cnt) |
                                (do_ram_read  &  do_ram_read_cnt)
                              )
                    ) begin
                    bank_req_valid_o <= 1'b1;
                    bank_req_o       <= req;
                end
                else begin
                    bank_req_valid_o <= 1'b0;
                end
            end
        end
    end

//=== tag pipe out
    assign tag_valid_muxed = |tag_valid;
    assign tag_hit_muxed   = |tag_hit;
    always@(*) begin
        tag_muxed = 'd0;
        itag_muxed = 'd0;
        for(int unsigned gto=0; gto<BANK_WAY_NUM; gto++) begin
            if(tag_hit[gto]) begin
                tag_muxed  = tag[gto];
                itag_muxed = itag[gto];
            end
        end
    end

    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            tag_valid_o <= 'd0;
            tag_hit_o   <= 'd0;
            tag_o       <= 'd0;
            itag_o      <= 'd0;
        end
        else begin
            if(bank_req_valid_o & ~bank_req_ready_i)
                tag_valid_o <= 1'b1;
            else begin
                if(req_do & (~do_ram_write | ~do_ram_write_cnt) & (~do_ram_read | ~do_ram_read_cnt)) begin
                    tag_valid_o <= tag_valid_muxed;
                    tag_hit_o   <= tag_hit_muxed;
                    tag_o       <= tag_muxed;
                    itag_o      <= itag_muxed;
                end
                else begin
                    tag_valid_o <= 1'b0;
                end
            end
        end
    end

//=== READY GEN
    assign bank_req_ready_o = (do_ram_write & ~do_ram_write_cnt) ? 1'b0 :
                              (do_ram_read  & ~do_ram_read_cnt)  ? 1'b0 :
                              req_ready;

//=== update plru
    always@(*) begin
        if(!do_ram_write_upd)
            upd_sel = 'd0;
        else begin
            upd_sel = plru_sel;
            for(int unsigned pi=0; pi<BANK_WAY_NUM; pi++) begin
                if(tag[pi].valid==1'b0 & ~(upd_do_write_ff & upd_do_write_upd_sel_ff[pi] &
                                          (upd_do_write_set_idx_ff == req.upd.bank_set_idx[BANK_SET_IDX_WIDTH-1:0])))
                    upd_sel = {{(BANK_WAY_NUM-1){1'b0}}, 1'b1} << pi;
            end
        end
    end
    assign plru_tag_hit = (|tag_hit) ? 'd0 : upd_sel;
    iommu_acd_mtlb_plru #(
    .WIDTH      (BANK_WAY_NUM   )  // = 8
    ) U_plru(
    .lu_hit         (plru_tag_hit           ),
    .lu_hit_valid   (req_do & req_is_upd    ),
    .plru_list_ori  (req_plru_list          ),
    .replace_en     (plru_sel               ),
    .plru_list_new  (plru_list              )
    );



endmodule
