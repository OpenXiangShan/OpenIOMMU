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

module iommu_atd_ptc_micro_tlb_entry_update #(
    parameter   CACHE_TYPE          = 0, // 0:S2PTC, 1:S1PTC
    parameter type          UPDATE_REQ_TYPE     = logic,
    parameter type          TAG_TYPE            = logic,
    parameter type          CONTENT_TYPE        = logic,
    parameter type          INV_TAG_TYPE        = logic,
    parameter   IDX_WIDTH           = 3,
    parameter   DEPTH               = 2**IDX_WIDTH
)(
    input  TAG_TYPE                             hit_tag_i,
    input  INV_TAG_TYPE                         inv_tag_i,
    input  CONTENT_TYPE                         content_i,
    input  logic                                update_req_valid_i,
    input  UPDATE_REQ_TYPE                      update_req_i,
    input  logic [DEPTH-1:0]                    valid_i,
    input  logic [IDX_WIDTH-1:0]                tag_i,
    input  logic [DEPTH-1:0]                    plru_idx_i,
    output logic                                update_o,
    output logic                                update_req_hit_o,
    input  logic [DEPTH-1:0]                    update_req_hit_list_i,
    input  logic                                csr_fctl_gxl_i,
    input  logic                                spare_in
);
//=== Declare
    logic                                       valid_o;
    logic                                       update_gv_i;
    logic [15:0]                                update_gscid_i;
    logic [19:0]                                update_pscid_i;
    logic [63:12]                               update_addr_i;
    logic                                       update_tag_hit;
    logic                                       update_enable;
    logic                                       all_valid;
    logic [DEPTH-1:0]                           tmp_vec;

//=== Main Code
    assign valid_o          = valid_i[tag_i];

generate
    if(CACHE_TYPE==0) begin : s2ptc_gv_i_gen
        assign update_gv_i      = 1'b1;
    end
    else begin : s1ptc_gv_i_gen
        assign update_gv_i      = update_req_i.gv;
    end
endgenerate

    assign update_gscid_i   = update_req_i.gscid;
    assign update_addr_i    = update_req_i.addr;

generate
    if(CACHE_TYPE==0) begin : s2ptc_tag_hit_gen
        assign update_pscid_i = 'd0;
        iommu_atd_ptc_micro_tlb_tag_hit #(
        .CACHE_TYPE (CACHE_TYPE             )  // = 0, // 0:S2PTC, 1:S1PTC
        ) U_update_tag_hit(
        .gv_i                   (update_gv_i                ),
        .gscid_i                (update_gscid_i             ),
        .pscid_i                (update_pscid_i             ),
        .addr_i                 (update_addr_i              ),
        .valid_i                (valid_o                    ),
        .hit_tag_gv             (1'b1                       ),
        .hit_tag_gscid          (hit_tag_i.gscid            ),
        .hit_tag_pscid          (20'd0                      ),
        .hit_tag_addr           (hit_tag_i.addr             ),
        .hit_tag_sxl            (1'b0                       ),
        .csr_gxl                (csr_fctl_gxl_i             ),
        .content_lvl            (content_i.lvl              ),
        .content_n              (content_i.N                ),
        .tag_hit                (update_tag_hit             )
        );
        assign update_req_hit_o         = update_tag_hit;
    end
    else begin : s1ptc_tag_hit_gen
        assign update_pscid_i = update_req_i.pscid;
        iommu_atd_ptc_micro_tlb_tag_hit #(
        .CACHE_TYPE (CACHE_TYPE                 )  // = 0, // 0:S2PTC, 1:S1PTC
        ) U_update_tag_hit(
        .gv_i                   (update_gv_i                ),
        .gscid_i                (update_gscid_i             ),
        .pscid_i                (update_pscid_i             ),
        .addr_i                 (update_addr_i              ),
        .valid_i                (valid_o                    ),
        .hit_tag_gv             (hit_tag_i.gv               ),
        .hit_tag_gscid          (hit_tag_i.gscid            ),
        .hit_tag_pscid          (hit_tag_i.pscid            ),
        .hit_tag_addr           (hit_tag_i.addr             ),
        .hit_tag_sxl            (hit_tag_i.sxl              ),
        .csr_gxl                (csr_fctl_gxl_i             ),
        .content_lvl            (content_i.lvl              ),
        .content_n              (content_i.N                ),
        .tag_hit                (update_tag_hit             )
        );
        assign update_req_hit_o         = update_tag_hit;
    end
endgenerate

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
