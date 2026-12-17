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
module acd_mtlb_ecc_dec import iommu_acd_pkg::*; #(
    parameter   DATA_WIDTH      = 128,
    parameter   ECC_WIDTH       = 8,
    parameter   SPARE_PARAM     = 0
)(
    input  logic [DATA_WIDTH-1:0]           dat_i,
    input  logic [ECC_WIDTH:0]              ecc_i,
    output logic [DATA_WIDTH-1:0]           dat_o,
    output logic [1:0]                      err_o,

    input  logic                            spare_in
);
    localparam RIDX_WIDTH = ECC_WIDTH+1;
    localparam CIDX_WIDTH = DATA_WIDTH+ECC_WIDTH+2;

    logic [CIDX_WIDTH-1:0]  darray[RIDX_WIDTH-1:0];
    logic                   parity[RIDX_WIDTH-1:0];
    logic [RIDX_WIDTH-1:0]  parity_bits;

    logic [DATA_WIDTH-1:0]  correct_bits;
    logic [RIDX_WIDTH-1:0]  dposidx[DATA_WIDTH-1:0];

    logic [ECC_WIDTH:0]     ecc_enc;
    logic [ECC_WIDTH:0]     ecc_xor;
    logic [RIDX_WIDTH-2:0]  d_pos_idx_l[DATA_WIDTH-1:0];
    logic                   d_pos_idx_h[DATA_WIDTH-1:0];
    acd_mtlb_ecc_enc  #(
    .DATA_WIDTH     (DATA_WIDTH     ), // = 128,
    .ECC_WIDTH      (ECC_WIDTH      ), // = 8,
    .SPARE_PARAM    (0              )  // = 0
    ) U_enc(
    .dat_i          (dat_i      ),
    .ecc_o          (ecc_enc    ),
    .spare_in       (1'b0       )
    );

    assign ecc_xor = ecc_enc ^ ecc_i;

    always@(*) begin
        for(int unsigned n=0; n<DATA_WIDTH; n++) begin
            d_pos_idx_l[n] = (n+1)+$clog2(1+(n+1)+$clog2(1+(n+1)));
            d_pos_idx_h[n] = ~(^d_pos_idx_l[n]);
            if({d_pos_idx_h[n],d_pos_idx_l[n]}==ecc_xor)
                correct_bits[n] = 1'b1;
            else
                correct_bits[n] = 1'b0;
        end
    end
    
    assign dat_o = dat_i^correct_bits;
    assign err_o[1] = (|ecc_xor) & (~(^ecc_xor));
    assign err_o[0] = (|ecc_xor) & (  ^ecc_xor) ;


endmodule



