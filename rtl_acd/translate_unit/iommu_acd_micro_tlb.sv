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

module iommu_acd_micro_tlb #(
    parameter               TLB_QIDX_WIDTH              = iommu_acd_pkg::TLB_QIDX_WIDTH,
    parameter type          INVALID_REQ_TYPE            = iommu_acd_pkg::INVALID_REQ_TYPE,
    parameter               MICRO_TLB_IDX_WIDTH         = iommu_acd_pkg::MICRO_TLB_IDX_WIDTH,
    parameter               MICRO_TLB_DEPTH             = 2**MICRO_TLB_IDX_WIDTH,
    parameter type          LOOKUP_REQ_TYPE             = iommu_acd_pkg::lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE             = iommu_acd_pkg::lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE             = iommu_acd_pkg::update_req_t,
    parameter               SPARE_PARAM                 = 0
)(
    input  logic                                        clk,
    input  logic                                        rstn,
    // LOOKUP                                           
    input  logic                                        lookup_req_valid_i,
    output logic                                        lookup_req_ready_o,
    input  LOOKUP_REQ_TYPE                              lookup_req_i,
    output logic                                        lookup_ack_valid_o,
    input  logic                                        lookup_ack_ready_i,
    output LOOKUP_ACK_TYPE                              lookup_ack_o,
    // UPDATE                                           
    input  logic                                        update_req_valid_i,
    input  UPDATE_REQ_TYPE                              update_req_i,
    input  logic                                        mtlb_update_req_valid_i,
    output logic                                        mtlb_update_req_ready_o,
    input  UPDATE_REQ_TYPE                              mtlb_update_req_i,
    // INV                                              
    input  logic                                        inv_req_valid_i,
    input  INVALID_REQ_TYPE                             inv_req_i,
    // INV_UPDATE_READY
    output logic                                        update_inv_ready_o,
    // MAIN_TLB                                         
    output logic                                        mtlb_lookup_req_valid_o,
    input  logic                                        mtlb_lookup_req_ready_i,
    output LOOKUP_REQ_TYPE                              mtlb_lookup_req_o,
    output logic                                        mtlb_refill_req_valid_o,
    input  logic                                        mtlb_refill_req_ready_i,
    output UPDATE_REQ_TYPE                              mtlb_refill_req_o,
    // CFG                                              
    input  logic                                        csr_fctl_gxl_i,
    input  logic                                        multi_hit_check_i,
    output logic                                        multi_hit_fault_o,                                             
    input  logic                                        spare_i                                               
);
//=== Declare ===
    typedef struct packed {
        logic                                           is_translated;
        logic                                           process_id_valid;
        logic [19:0]                                    process_id;
        logic [23:0]                                    device_id;
        logic [63:12]                                   va;
    } microtlb_tag_t;

    typedef struct packed {
        logic [61:12]                                   GPPN;
        logic [19:0]                                    PSCID;
        logic [15:0]                                    GSCID;
    } microtlb_inv_tag_t;

    typedef struct packed {
        logic [1:0]                                     PBMT;
        logic                                           ENATS;
        logic                                           T2GPA;
        logic                                           DTF;
        logic                                           PDTV;
        logic                                           DPE;
        logic                                           SXL;
        logic                                           ENS;
        logic                                           SUM;
        logic                                           S1_D;
        logic                                           S2_D;
        logic                                           SADE;
        logic                                           GADE;
        logic                                           N;
        logic [4:0]                                     S1_PERM;        // G U X W R
        logic [4:0]                                     S2_PERM;        // G U X W R
        logic [1:0]                                     S1SIZE;         // 00:4K; 01:2M; 10:1G; 11:512G
        logic [1:0]                                     S2SIZE;         //
        logic [3:0]                                     S1MODE;
        logic [3:0]                                     S2MODE;
        logic [3:0]                                     PDTMODE;
        logic [63:12]                                   PPN;
    } microtlb_content_t;

    logic            [MICRO_TLB_DEPTH-1:0]              entry_lookup_req_valid_i;
    LOOKUP_REQ_TYPE  [MICRO_TLB_DEPTH-1:0]              entry_lookup_req_i      ;
    logic            [MICRO_TLB_DEPTH-1:0]              entry_lookup_ack_valid_o;
    logic            [MICRO_TLB_DEPTH-1:0]              entry_lookup_ack_ready_i;
    LOOKUP_ACK_TYPE                                     entry_lookup_ack_o[MICRO_TLB_DEPTH-1:0];
    logic            [MICRO_TLB_DEPTH-1:0]              entry_update_req_valid_i;
    UPDATE_REQ_TYPE  [MICRO_TLB_DEPTH-1:0]              entry_update_req_i      ;
    logic            [MICRO_TLB_DEPTH-1:0]              entry_inv_req_valid_i   ;
    INVALID_REQ_TYPE [MICRO_TLB_DEPTH-1:0]              entry_inv_req_i         ;
    logic            [MICRO_TLB_DEPTH-1:0]              entry_csr_fctl_gxl_i    ;
    logic            [MICRO_TLB_DEPTH-1:0]              entry_valid_o           ;
    microtlb_tag_t   [MICRO_TLB_DEPTH-1:0]              entry_hit_tag_o         ;
    microtlb_inv_tag_t [MICRO_TLB_DEPTH-1:0]            entry_inv_tag_o         ;
    microtlb_content_t [MICRO_TLB_DEPTH-1:0]            entry_content_o         ;

    logic            [MICRO_TLB_DEPTH-1:0]              entry_update_req_hit_o  ;

    logic [MICRO_TLB_DEPTH-1:0]                         plru_idx;
    logic [MICRO_TLB_DEPTH-1:0]                         lu_hit_list;
    logic [MICRO_TLB_DEPTH-1:0]                         lu_hit_masked;

    logic                                               multi_hit_flag;

    LOOKUP_REQ_TYPE                                     lookup_req_ff;
    LOOKUP_ACK_TYPE                                     lookup_ack;

    logic [MICRO_TLB_DEPTH-1:0]                         plru_list;
    logic                                               plru_valid;

    logic                                               lookup_ack_ready;

    UPDATE_REQ_TYPE                                     update_req_muxed;

    logic                                               all_entry_valid;
    microtlb_tag_t                                      mtlb_refill_tag_or_t;
    microtlb_inv_tag_t                                  mtlb_refill_itag_or_t;
    microtlb_content_t                                  mtlb_refill_content_or_t;
    logic                                               entry_update_req_ready;

//=== Main Code ===
//=== UPDATE
    assign update_req_muxed =   mtlb_update_req_valid_i ? mtlb_update_req_i :
                                update_req_valid_i      ? update_req_i      : 'd0;

    assign plru_list  = (|entry_lookup_ack_valid_o) ? lu_hit_list :                 // PLRU updated with lookup_hit
                        (|entry_update_req_valid_i) ? entry_update_req_valid_i:     // PLRU updated with update, make sure no later update 
                                                      'd0;
    assign plru_valid = (|entry_lookup_ack_valid_o & lookup_ack_ready_i) | (|entry_update_req_valid_i & entry_update_req_ready);

    iommu_acd_micro_tlb_plru#(
        .WIDTH          (MICRO_TLB_DEPTH            )
    ) U_plru(
        .clk_i          (clk                        ),
        .rst_ni         (rstn                       ),
        .lu_hit         (plru_list                  ),
        .lu_hit_valid   (plru_valid                 ),
        .replace_en     (plru_idx                   )
    );

genvar ss;
generate
    for(ss=0; ss<MICRO_TLB_DEPTH; ss++) begin : entry_updte_gen
        iommu_acd_micro_tlb_entry_update_wrap #(
        .UPDATE_REQ_TYPE    (UPDATE_REQ_TYPE    ), // = logic,
        .TAG_TYPE           (microtlb_tag_t     ), // = logic,
        .CONTENT_TYPE       (microtlb_content_t ), // = logic,
        .INV_TAG_TYPE       (microtlb_inv_tag_t ), // = logic,
        .IDX_WIDTH          (MICRO_TLB_IDX_WIDTH) //= 3,
        ) U_entry_updte(
        .hit_tag_i          (entry_hit_tag_o                    [ss]),
        .inv_tag_i          (entry_inv_tag_o                    [ss]),
        .content_i          (entry_content_o                    [ss]),
        .update_req_valid_i (mtlb_update_req_valid_i | update_req_valid_i),
        .update_req_i       (update_req_muxed                       ),
        .valid_i            (entry_valid_o                          ),
        .tag_i              (MICRO_TLB_IDX_WIDTH'(ss)               ),
        .plru_idx_i         (plru_idx                               ),
        .update_o           (entry_update_req_valid_i           [ss]),
        .csr_fctl_gxl_i     (entry_csr_fctl_gxl_i               [ss]),
        .update_req_hit_o   (entry_update_req_hit_o             [ss]),
        .update_req_hit_list_i(entry_update_req_hit_o               ),
        .spare_in           (1'b0                                   ) 
        );
    end
endgenerate

//=== ready
    // microTLB active priority in decreasing order: MTLB_UPDATE, UPD_INV, LOOKUP
    // external control logic should guarantee that UPD_REQ and INV_REQ never at the same cycle, and the priority control for UPD&INV is outside microTLB
    assign update_inv_ready_o = mtlb_update_req_valid_i ? 1'b0 : 
                                update_req_valid_i      ? entry_update_req_ready :
                                                          1'b1;
    // when mainTLB can not accept LOOKUP, block LOOKUP input
    assign lookup_req_ready_o = (mtlb_update_req_valid_i | update_req_valid_i | inv_req_valid_i) ? 1'b0 : lookup_ack_ready;
    assign all_entry_valid = &entry_valid_o;
    assign entry_update_req_ready = all_entry_valid ?                                                               // when all entry occupied
                                                        (   (|entry_update_req_valid_i) ? mtlb_refill_req_ready_i : // do have one entry swap-out, check the refill ready from MTLB
                                                                                        1'b1    )                   // no entry swap-out, just accept the update_req and drop it,
                                                        : 1'b1;                                                     // not all entry occupied, no swap-out concern
    assign mtlb_update_req_ready_o= entry_update_req_ready;

//=== mtlb refill
    assign mtlb_refill_req_valid_o = all_entry_valid & (|entry_update_req_valid_i);

    always@(*) begin
        mtlb_refill_tag_or_t    = 'd0;
        mtlb_refill_itag_or_t   = 'd0;
        mtlb_refill_content_or_t= 'd0;
        for(int unsigned rfil=0; rfil<MICRO_TLB_DEPTH; rfil++) begin
            if(entry_update_req_valid_i[rfil]) begin
                mtlb_refill_tag_or_t    = entry_hit_tag_o[rfil];
                mtlb_refill_itag_or_t   = entry_inv_tag_o[rfil];
                mtlb_refill_content_or_t= entry_content_o[rfil];
            end
        end
    end

    assign mtlb_refill_req_o.idx                = {1'b0, TLB_QIDX_WIDTH'(0)};
    assign mtlb_refill_req_o.is_translated      = mtlb_refill_tag_or_t.is_translated;
    assign mtlb_refill_req_o.process_id_valid   = mtlb_refill_tag_or_t.process_id_valid;
    assign mtlb_refill_req_o.PBMT               = mtlb_refill_content_or_t.PBMT     ;
    assign mtlb_refill_req_o.GPPN               = mtlb_refill_itag_or_t.GPPN;
    assign mtlb_refill_req_o.ENATS              = mtlb_refill_content_or_t.ENATS    ;
    assign mtlb_refill_req_o.T2GPA              = mtlb_refill_content_or_t.T2GPA    ;
    assign mtlb_refill_req_o.DTF                = mtlb_refill_content_or_t.DTF      ;
    assign mtlb_refill_req_o.PDTV               = mtlb_refill_content_or_t.PDTV     ;
    assign mtlb_refill_req_o.DPE                = mtlb_refill_content_or_t.DPE      ;
    assign mtlb_refill_req_o.SXL                = mtlb_refill_content_or_t.SXL      ;
    assign mtlb_refill_req_o.ENS                = mtlb_refill_content_or_t.ENS      ;
    assign mtlb_refill_req_o.SUM                = mtlb_refill_content_or_t.SUM      ;
    assign mtlb_refill_req_o.S1_D               = mtlb_refill_content_or_t.S1_D     ;
    assign mtlb_refill_req_o.S2_D               = mtlb_refill_content_or_t.S2_D     ;
    assign mtlb_refill_req_o.SADE               = mtlb_refill_content_or_t.SADE     ;
    assign mtlb_refill_req_o.GADE               = mtlb_refill_content_or_t.GADE     ;
    assign mtlb_refill_req_o.N                  = mtlb_refill_content_or_t.N        ;
    assign mtlb_refill_req_o.S1_PERM            = mtlb_refill_content_or_t.S1_PERM  ;
    assign mtlb_refill_req_o.S2_PERM            = mtlb_refill_content_or_t.S2_PERM  ;
    assign mtlb_refill_req_o.S1SIZE             = mtlb_refill_content_or_t.S1SIZE   ;
    assign mtlb_refill_req_o.S2SIZE             = mtlb_refill_content_or_t.S2SIZE   ;
    assign mtlb_refill_req_o.S1MODE             = mtlb_refill_content_or_t.S1MODE   ;
    assign mtlb_refill_req_o.S2MODE             = mtlb_refill_content_or_t.S2MODE   ;
    assign mtlb_refill_req_o.PDTMODE            = mtlb_refill_content_or_t.PDTMODE  ;
    assign mtlb_refill_req_o.PSCID              = mtlb_refill_itag_or_t.PSCID;
    assign mtlb_refill_req_o.GSCID              = mtlb_refill_itag_or_t.GSCID;
    assign mtlb_refill_req_o.PPN                = mtlb_refill_content_or_t.PPN;
    assign mtlb_refill_req_o.process_id         = mtlb_refill_tag_or_t.process_id;
    assign mtlb_refill_req_o.device_id          = mtlb_refill_tag_or_t.device_id;
    assign mtlb_refill_req_o.va                 = mtlb_refill_tag_or_t.va;

//=== multi_hit
    assign lu_hit_masked = lu_hit_list & entry_lookup_ack_valid_o;
    iommu_multi_bit_1_check#(MICRO_TLB_DEPTH) 
    U_multi_hit_check(
    .din        (lu_hit_masked), 
    .ok         (multi_hit_flag)
    );
    assign multi_hit_fault_o = multi_hit_check_i ? multi_hit_flag : 1'b0;

//=== LOOKUP_ACK & MAIN_TLB_LOOKUP
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            lookup_req_ff <= 'd0;
        // bug_fix, lookup_req_ff may updated with following req as the lookup_req_ready_o is update 1 cycle delay with input req. 20241030
        else if(lookup_req_valid_i & lookup_req_ready_o)
            lookup_req_ff <= lookup_req_i;
    end

    assign lookup_ack_valid_o = |lu_hit_masked;
    
    always@(*) begin
        lookup_ack_o        = 'd0;
        lookup_ack          = 'd0;
        for(int unsigned kk=0; kk<MICRO_TLB_DEPTH; kk++) begin
            if(lu_hit_masked[kk]) begin
                lookup_ack              = entry_lookup_ack_o[kk];
                lookup_ack_o.idx        = lookup_req_ff.idx     ;
                lookup_ack_o.hit        = lookup_ack.hit        ;
                lookup_ack_o.PBMT       = lookup_ack.PBMT       ;
                lookup_ack_o.GPPN       = lookup_ack.GPPN       ;
                lookup_ack_o.ENATS      = lookup_ack.ENATS      ;
                lookup_ack_o.T2GPA      = lookup_ack.T2GPA      ;
                lookup_ack_o.DTF        = lookup_ack.DTF        ;
                lookup_ack_o.PDTV       = lookup_ack.PDTV       ;
                lookup_ack_o.DPE        = lookup_ack.DPE        ;
                lookup_ack_o.SXL        = lookup_ack.SXL        ;
                lookup_ack_o.ENS        = lookup_ack.ENS        ;
                lookup_ack_o.SUM        = lookup_ack.SUM        ;
                lookup_ack_o.S1_D       = lookup_ack.S1_D       ;
                lookup_ack_o.S2_D       = lookup_ack.S2_D       ;
                lookup_ack_o.SADE       = lookup_ack.SADE       ;
                lookup_ack_o.GADE       = lookup_ack.GADE       ;
                lookup_ack_o.N          = lookup_ack.N          ;
                lookup_ack_o.S1_PERM    = lookup_ack.S1_PERM    ;      // G U X W R
                lookup_ack_o.S2_PERM    = lookup_ack.S2_PERM    ;      // G U X W R
                lookup_ack_o.S1SIZE     = lookup_ack.S1SIZE     ;      // 00:4K; 01:2M; 10:1G; 11:512G
                lookup_ack_o.S2SIZE     = lookup_ack.S2SIZE     ;      // 
                lookup_ack_o.S1MODE     = lookup_ack.S1MODE     ;
                lookup_ack_o.S2MODE     = lookup_ack.S2MODE     ;
                lookup_ack_o.PDTMODE    = lookup_ack.PDTMODE    ;
                lookup_ack_o.GSCID      = lookup_ack.GSCID      ;
                lookup_ack_o.PSCID      = lookup_ack.PSCID      ;
                lookup_ack_o.PPN        = lookup_ack.PPN        ;
            end
        end
    end

    assign mtlb_lookup_req_valid_o  = (|entry_lookup_ack_valid_o) & (lu_hit_masked=='d0);
    assign mtlb_lookup_req_o        = lookup_req_ff;

    assign lookup_ack_ready         = mtlb_lookup_req_valid_o ? mtlb_lookup_req_ready_i : lookup_ack_ready_i;

//=== entry inst ===
genvar i;
generate
    for(i=0; i<MICRO_TLB_DEPTH; i++) begin : micro_tlb_entry_gen
        assign entry_lookup_req_valid_i [i] = lookup_req_valid_i & lookup_req_ready_o;
        assign entry_lookup_req_i       [i] = lookup_req_i      ;
        assign entry_lookup_ack_ready_i [i] = lookup_ack_ready  ;
        assign entry_update_req_i       [i] = update_req_muxed  ;
        assign entry_inv_req_valid_i    [i] = inv_req_valid_i    & update_inv_ready_o;
        assign entry_inv_req_i          [i] = inv_req_i         ;
        assign entry_csr_fctl_gxl_i     [i] = csr_fctl_gxl_i    ;
        assign lu_hit_list              [i] = entry_lookup_ack_o[i].hit  ;

        iommu_acd_micro_tlb_entry #(
        .INVALID_REQ_TYPE           (INVALID_REQ_TYPE           ), // = logic,
        .LOOKUP_REQ_TYPE            (LOOKUP_REQ_TYPE            ), // = logic,
        .LOOKUP_ACK_TYPE            (LOOKUP_ACK_TYPE            ), // = logic,
        .UPDATE_REQ_TYPE            (UPDATE_REQ_TYPE            ), // = logic,
        .TAG_TYPE                   (microtlb_tag_t             ), // = logic,
        .CONTENT_TYPE               (microtlb_content_t         ), // = logic,
        .INV_TAG_TYPE               (microtlb_inv_tag_t         ), // = logic,
        .SPARE_PARAM                (0                          )  // = 0
        ) u_micro_tlb_entry(                                                                
        .clk                        (clk                        ),
        .rstn                       (rstn                       ),
        .lookup_req_valid_i         (entry_lookup_req_valid_i   [i]),
        .lookup_req_i               (entry_lookup_req_i         [i]),
        .lookup_ack_valid_o         (entry_lookup_ack_valid_o   [i]),
        .lookup_ack_ready_i         (entry_lookup_ack_ready_i   [i]),
        .lookup_ack_o               (entry_lookup_ack_o         [i]),
        .update_req_valid_i         (entry_update_req_valid_i   [i] & entry_update_req_ready),
        .update_req_i               (entry_update_req_i         [i]),
        .inv_req_valid_i            (entry_inv_req_valid_i      [i]),
        .inv_req_i                  (entry_inv_req_i            [i]),
        .csr_fctl_gxl_i             (entry_csr_fctl_gxl_i       [i]),
        .valid_o                    (entry_valid_o              [i]),
        .hit_tag_o                  (entry_hit_tag_o            [i]),
        .inv_tag_o                  (entry_inv_tag_o            [i]),
        .content_o                  (entry_content_o            [i]),
        .spare_i                    (1'b0                       ) 
        );
    end
endgenerate


endmodule
