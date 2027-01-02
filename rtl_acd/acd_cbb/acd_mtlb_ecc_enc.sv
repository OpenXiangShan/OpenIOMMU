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
module acd_mtlb_ecc_enc import iommu_acd_pkg::*; #(
    parameter   DATA_WIDTH      = 128,
    parameter   ECC_WIDTH       = 8,
    parameter   SPARE_PARAM     = 0
)(
    input  logic [DATA_WIDTH-1:0]           dat_i,
    output logic [ECC_WIDTH:0]              ecc_o,

    input  logic                            spare_in
);
    localparam RIDX_WIDTH = ECC_WIDTH;
    localparam CIDX_WIDTH = DATA_WIDTH+ECC_WIDTH+2;

    logic [CIDX_WIDTH-1:0]  darray[RIDX_WIDTH-1:0];
    logic [CIDX_WIDTH-1:0]  larray;
    logic                   parity[RIDX_WIDTH-1:0];
    logic                   lparity;

genvar i,j;
generate
    for(i=0; i<RIDX_WIDTH; i++) begin: row_gen
        for(j=0; j<CIDX_WIDTH; j++) begin: col_gen
            if(j==0) begin: col0_gen                    // col0
                assign darray[i][j] = 1'b0;
            end
            else if(j==CIDX_WIDTH-1)begin: lastcol_gen
                assign darray[i][j] = 1'b0;
            end
            else if(p_col_check(j)==1) begin: p_col_gen // col1,2,4,8...2^x
                assign darray[i][j] = 1'b0;
            end
            else begin: d_col_gen                       // col data
                //logic [$clog2(DATA_WIDTH)-1:0] dbitidx;
                //assign dbitidx = d_bit_idx(j);
                localparam dbitidx = d_bit_idx(j);
                if(j[i]==1'b1) begin
                    assign darray[i][j]  = dat_i[dbitidx];
                end
                else begin
                    assign darray[i][j]  = 1'b0;
                end
            end
        end
    end
endgenerate

genvar k;
generate
//    always@(*) begin
//        for(int unsigned k=0; k<=RIDX_WIDTH-1; k++) begin: non_last_array_parity_gen
        for(k=0; k<=RIDX_WIDTH-1; k++) begin: parity_cal_gen
            assign parity[k] = ^darray[k];
        end
//    end
endgenerate

genvar m;
generate
    for(m=0; m<CIDX_WIDTH; m++) begin: lastrow_gen
        if(m==0) begin: col0_gen
            assign larray[m] = 1'b0;
        end
        else if(m==CIDX_WIDTH-1) begin: lastcol_gen
            assign larray[m] = 1'b0;
        end
        else if(p_col_check(m)==1) begin: p_col_gen
            //logic [$clog2(CIDX_WIDTH):0] pbitidx;
            //assign pbitidx = p_bit_idx(m);
            localparam pbitidx = p_bit_idx(m);
            assign larray[m] = parity[pbitidx];
        end
        else begin : d_col_gen
            //logic [$clog2(DATA_WIDTH)-1:0] dbitidx;
            //assign dbitidx = d_bit_idx(m);
            localparam dbitidx = d_bit_idx(m);
            assign larray[m] = dat_i[dbitidx];
        end
    end
endgenerate

    assign lparity = ^larray;

genvar n;
generate
//    always@(*) begin
        for(n=0; n<ECC_WIDTH; n++) begin
            assign ecc_o[n] = parity[n];
        end

        assign ecc_o[ECC_WIDTH] = lparity;
//    end
endgenerate


endmodule
