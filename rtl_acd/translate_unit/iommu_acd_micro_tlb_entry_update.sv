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

module iommu_acd_micro_tlb_entry_update #(
    parameter type          UPDATE_REQ_TYPE     = iommu_acd_pkg::update_req_t,
    parameter type          TAG_TYPE            = iommu_acd_pkg::microtlb_tag_t,
    parameter type          CONTENT_TYPE        = iommu_acd_pkg::microtlb_content_t,
    parameter type          INV_TAG_TYPE        = iommu_acd_pkg::microtlb_inv_tag_t,
    parameter   IDX_WIDTH           = 3,
    parameter   DEPTH               = 2**IDX_WIDTH
)(
    input  TAG_TYPE                         hit_tag_i           ,
    input  INV_TAG_TYPE                     inv_tag_i           ,
    input  CONTENT_TYPE                     content_i           ,
    input  logic                            update_req_valid_i  ,
    input  UPDATE_REQ_TYPE                  update_req_i        ,
    input  logic [DEPTH-1:0]                valid_i             ,
    input  logic [IDX_WIDTH-1:0]            tag_i               ,
    input  logic [DEPTH-1:0]                plru_idx_i          ,
    output logic                            update_o            ,
    input  logic                            csr_fctl_gxl_i      ,
    output logic                            update_req_hit_o    ,
    input  logic [DEPTH-1:0]                update_req_hit_list_i,
    input  logic                            spare_in             
);

//=== Declare
    logic                                   valid_o;
    logic [63:12]                           update_iova_i;
    logic [23:0]                            update_device_id_i;
    logic [19:0]                            update_process_id_i;
    logic                                   update_process_id_valid_i;
    logic                                   update_is_translated_i;
    logic                                   update_device_id_hit;
    logic                                   update_process_id_hit;
    logic                                   update_translated_hit;
    logic                                   update_va_hit;
    logic                                   update_vpn0_hit;
    logic                                   update_vpn1_hit;
    logic                                   update_vpn2_hit;
    logic                                   update_vpn3_hit;
    logic                                   update_vpn4_hit;
    logic                                   update_tag_hit;

    logic [21:12]                           update_vpn0_sv32;
    logic [31:22]                           update_vpn1_sv32;
    logic [21:12]                           update_vpn0_sv32x4;
    logic [33:22]                           update_vpn1_sv32x4;
    logic [33:12]                           update_ppn_sv32;

    logic [20:12]                           update_vpn0_sv39;
    logic [29:21]                           update_vpn1_sv39;
    logic [38:30]                           update_vpn2_sv39;
    logic [20:12]                           update_vpn0_sv39x4;
    logic [29:21]                           update_vpn1_sv39x4;
    logic [40:30]                           update_vpn2_sv39x4;    //
    logic [55:12]                           update_ppn_sv39;

    logic [20:12]                           update_vpn0_sv48;
    logic [29:21]                           update_vpn1_sv48;
    logic [38:30]                           update_vpn2_sv48;
    logic [47:39]                           update_vpn3_sv48;
    logic [20:12]                           update_vpn0_sv48x4;
    logic [29:21]                           update_vpn1_sv48x4;
    logic [38:30]                           update_vpn2_sv48x4;
    logic [49:39]                           update_vpn3_sv48x4;    //
    logic [55:12]                           update_ppn_sv48;

    logic [20:12]                           update_vpn0_sv57;
    logic [29:21]                           update_vpn1_sv57;
    logic [38:30]                           update_vpn2_sv57;
    logic [47:39]                           update_vpn3_sv57;
    logic [56:48]                           update_vpn4_sv57;
    logic [20:12]                           update_vpn0_sv57x4;
    logic [29:21]                           update_vpn1_sv57x4;
    logic [38:30]                           update_vpn2_sv57x4;
    logic [47:39]                           update_vpn3_sv57x4;
    logic [58:48]                           update_vpn4_sv57x4;
    logic [55:12]                           update_ppn_sv57;

    logic [63:57]                           update_vpn5_sv;
    logic [63:59]                           update_vpn5_svx4;

    logic                                   s1_bare;
    logic                                   s1_sv32;
    logic                                   s1_sv39;
    logic                                   s1_sv48;
    logic                                   s1_sv57;
    logic                                   s2_bare;
    logic                                   s2_sv32x4;
    logic                                   s2_sv39x4;
    logic                                   s2_sv48x4;
    logic                                   s2_sv57x4;
    logic                                   s1_2m;
    logic                                   s2_2m;
    logic                                   is_2m;
    logic                                   s1_1g;
    logic                                   s2_1g;
    logic                                   is_1g;
    logic                                   s1_512g;
    logic                                   s2_512g;
    logic                                   is_512g;

    logic                                       update_enable;
    logic                                       all_valid;
    logic [DEPTH-1:0]                           tmp_vec;

//=== Main Code
    assign valid_o                          = valid_i[tag_i];
    assign update_device_id_i               = update_req_i.device_id;
    assign update_process_id_i              = update_req_i.process_id;
    assign update_process_id_valid_i        = update_req_i.process_id_valid;
    assign update_is_translated_i           = update_req_i.is_translated;
    assign update_iova_i                    = update_req_i.va;
    assign update_vpn0_sv32                 = update_iova_i[21:12];
    assign update_vpn1_sv32                 = update_iova_i[31:22];
    assign update_vpn0_sv32x4               = update_iova_i[21:12];
    assign update_vpn1_sv32x4               = update_iova_i[33:22];
    assign update_vpn0_sv39                 = update_iova_i[20:12];
    assign update_vpn1_sv39                 = update_iova_i[29:21];
    assign update_vpn2_sv39                 = update_iova_i[38:30];
    assign update_vpn0_sv39x4               = update_iova_i[20:12];
    assign update_vpn1_sv39x4               = update_iova_i[29:21];
    assign update_vpn2_sv39x4               = update_iova_i[40:30];
    assign update_vpn0_sv48                 = update_iova_i[20:12];
    assign update_vpn1_sv48                 = update_iova_i[29:21];
    assign update_vpn2_sv48                 = update_iova_i[38:30];
    assign update_vpn3_sv48                 = update_iova_i[47:39];
    assign update_vpn0_sv48x4               = update_iova_i[20:12];
    assign update_vpn1_sv48x4               = update_iova_i[29:21];
    assign update_vpn2_sv48x4               = update_iova_i[38:30];
    assign update_vpn3_sv48x4               = update_iova_i[49:39];
    assign update_vpn0_sv57                 = update_iova_i[20:12];
    assign update_vpn1_sv57                 = update_iova_i[29:21];
    assign update_vpn2_sv57                 = update_iova_i[38:30];
    assign update_vpn3_sv57                 = update_iova_i[47:39];
    assign update_vpn4_sv57                 = update_iova_i[56:48];
    assign update_vpn0_sv57x4               = update_iova_i[20:12];
    assign update_vpn1_sv57x4               = update_iova_i[29:21];
    assign update_vpn2_sv57x4               = update_iova_i[38:30];
    assign update_vpn3_sv57x4               = update_iova_i[47:39];
    assign update_vpn4_sv57x4               = update_iova_i[58:48];
    assign update_vpn5_sv                   = update_iova_i[63:57];
    assign update_vpn5_svx4                 = update_iova_i[63:59];

    assign s1_bare                          = content_i.S1MODE=='d0;
    assign s1_sv32                          = content_i.SXL ? content_i.S1MODE=='d8 : 1'b0;
    assign s1_sv39                          = content_i.SXL ? 1'b0                : content_i.S1MODE=='d8;
    assign s1_sv48                          = content_i.SXL ? 1'b0                : content_i.S1MODE=='d9;
    assign s1_sv57                          = content_i.SXL ? 1'b0                : content_i.S1MODE=='d10;
    assign s2_bare                          = content_i.S2MODE=='d0;
    assign s2_sv32x4                        = csr_fctl_gxl_i ? content_i.S2MODE=='d8 : 1'b0;
    assign s2_sv39x4                        = csr_fctl_gxl_i ? 1'b0                : content_i.S2MODE=='d8;
    assign s2_sv48x4                        = csr_fctl_gxl_i ? 1'b0                : content_i.S2MODE=='d9;
    assign s2_sv57x4                        = csr_fctl_gxl_i ? 1'b0                : content_i.S2MODE=='d10;
    assign s1_2m                            = content_i.S1SIZE == 'b01;
    assign s2_2m                            = content_i.S2SIZE == 'b01;
    assign is_2m                            = (~s1_bare & ~s2_bare) ? ((s2_2m & (s1_2m | s1_1g | s1_512g)) | (s1_2m & (s2_2m | s2_1g | s2_512g))) :
                                                                      ((s2_2m & ~s2_bare) | (s1_2m & ~s1_bare));
    assign s1_1g                            = content_i.S1SIZE == 'b10;
    assign s2_1g                            = content_i.S2SIZE == 'b10;
    assign is_1g                            = (~s1_bare & ~s2_bare) ? ((s2_1g & (s1_1g | s1_512g)) | (s1_1g & (s2_1g | s2_512g))) :
                                                                      ((s2_1g & ~s2_bare) | (s1_1g & ~s1_bare));
    assign s1_512g                          = content_i.S1SIZE == 'b11;
    assign s2_512g                          = content_i.S2SIZE == 'b11;
    assign is_512g                          = (~s1_bare & ~s2_bare) ? (s2_512g & s1_512g) :
                                                              ((s2_512g & ~s2_bare) | (s1_512g & ~s1_bare));

    iommu_acd_micro_tlb_tag_hit #(
    ) U_update_tag_hit(
    .vpn0_sv32                              (update_vpn0_sv32           ),
    .vpn1_sv32                              (update_vpn1_sv32           ),
    .vpn0_sv32x4                            (update_vpn0_sv32x4         ),
    .vpn1_sv32x4                            (update_vpn1_sv32x4         ),
    .vpn0_sv39                              (update_vpn0_sv39           ),
    .vpn1_sv39                              (update_vpn1_sv39           ),
    .vpn2_sv39                              (update_vpn2_sv39           ),
    .vpn0_sv39x4                            (update_vpn0_sv39x4         ),
    .vpn1_sv39x4                            (update_vpn1_sv39x4         ),
    .vpn2_sv39x4                            (update_vpn2_sv39x4         ),
    .vpn0_sv48                              (update_vpn0_sv48           ),
    .vpn1_sv48                              (update_vpn1_sv48           ),
    .vpn2_sv48                              (update_vpn2_sv48           ),
    .vpn3_sv48                              (update_vpn3_sv48           ),
    .vpn0_sv48x4                            (update_vpn0_sv48x4         ),
    .vpn1_sv48x4                            (update_vpn1_sv48x4         ),
    .vpn2_sv48x4                            (update_vpn2_sv48x4         ),
    .vpn3_sv48x4                            (update_vpn3_sv48x4         ),
    .vpn0_sv57                              (update_vpn0_sv57           ),
    .vpn1_sv57                              (update_vpn1_sv57           ),
    .vpn2_sv57                              (update_vpn2_sv57           ),
    .vpn3_sv57                              (update_vpn3_sv57           ),
    .vpn4_sv57                              (update_vpn4_sv57           ),
    .vpn0_sv57x4                            (update_vpn0_sv57x4         ),
    .vpn1_sv57x4                            (update_vpn1_sv57x4         ),
    .vpn2_sv57x4                            (update_vpn2_sv57x4         ),
    .vpn3_sv57x4                            (update_vpn3_sv57x4         ),
    .vpn4_sv57x4                            (update_vpn4_sv57x4         ),
    .vpn5_sv                                (update_vpn5_sv             ),
    .vpn5_svx4                              (update_vpn5_svx4           ),
    .device_id_i                            (update_device_id_i         ),
    .process_id_valid_i                     (update_process_id_valid_i  ),
    .process_id_i                           (update_process_id_i        ),
    .is_translated_i                        (update_is_translated_i     ),
    .valid_i                                (valid_o                    ),
    .hit_tag_device_id                      (hit_tag_i.device_id        ),
    .hit_tag_process_id_valid               (hit_tag_i.process_id_valid ),
    .hit_tag_process_id                     (hit_tag_i.process_id       ),
    .hit_tag_is_translated                  (hit_tag_i.is_translated    ),
    .hit_tag_va                             (hit_tag_i.va               ),
    .content_n                              (content_i.N                ),
    .s1_bare                                (s1_bare                    ),
    .s1_sv32                                (s1_sv32                    ),
    .s1_sv39                                (s1_sv39                    ),
    .s1_sv48                                (s1_sv48                    ),
    .s2_bare                                (s2_bare                    ),
    .s2_sv32x4                              (s2_sv32x4                  ),
    .s2_sv39x4                              (s2_sv39x4                  ),
    .s2_sv48x4                              (s2_sv48x4                  ),
    .is_2m                                  (is_2m                      ),
    .is_1g                                  (is_1g                      ),
    .is_512g                                (is_512g                    ),
    .tag_hit                                (update_tag_hit             ) 
    );

    assign update_req_hit_o = update_tag_hit;

    // On a miss, fill the first invalid entry or use PLRU when all entries are valid.
    assign update_enable = update_req_valid_i & ~(|update_req_hit_list_i);
    assign all_valid = &valid_i;

    always@(*) begin
        for(int unsigned i = 0; i < DEPTH; i++) begin
            if (i < tag_i)
                tmp_vec[i] = valid_i[i];
            else
                tmp_vec[i] = 1'b1;
        end
    end

    assign update_o = (all_valid ? plru_idx_i[tag_i] :                      // when all entry occpuied, update indicated by plru
                                   ((&tmp_vec) & (~valid_i[tag_i]))         // otherwise, select an empty entry
                       ) & update_enable;

endmodule
