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

module iommu_atd_fq #(
//    parameter    RISCV_VLEN   = 64,
    parameter  RISCV_GLEN   = 41,
    parameter  RISCV_PLEN   = 56
) (
    input                           iommu_clk,
    input                           iommu_rstn,

    input   [43:0]                  iommu_fqb_ppn_i,
    input   [4:0]                   iommu_fqb_size_i,
    input   [31:0]                  iommu_fqh_i,

    input   [3:0]                   iommu_fqcsr_i,
    output  [3:0]                   iommu_fqcsr_o,
    input                           iommu_fip_clr_i,
    output                          iommu_fip_en_o,
    output  [31:0]                  iommu_fqt_o,

    //from ACD
    input                           fq_acd_valid_i,
    input   [255:0]                 fq_acd_record_i,
    output                          fq_acd_ready_o,

    //from CDW
    input                           fq_cdw_valid_i,
    input   [255:0]                 fq_cdw_record_i,
    output                          fq_cdw_ready_o,

    //from PTW
    input                           fq_ptw_valid_i,
    input   [255:0]                 fq_ptw_record_i,
    output                          fq_ptw_ready_o,

    //fq
    output                          fq_awvalid_o,
    input                           fq_awready_i,
    output  [3:0]                   fq_awid_o,
    output  [RISCV_PLEN-1:0]        fq_awaddr_o,
    output  [7:0]                   fq_awlen_o,
    output                          fq_wvalid_o,
    input                           fq_wready_i,
    output  [3:0]                   fq_wid_o,
    output                          fq_wlast_o,
    output  [31:0]                  fq_wstrb_o,
    output  [255:0]                 fq_wdata_o,

    input                           fq_bvalid_i,
    output                          fq_bready_o,
    input [3:0]                     fq_bid_i,
    input [1:0]                     fq_bresp_i
);

    localparam  logic   [1:0]   BURST_INCR                  = 2'b01;
    localparam  logic   [1:0]   RESP_OKAY                   = 2'b00;
    localparam  logic   [31:0]  RO_REG_FQT                  = 32'd0;
    // FSM states
    enum logic [3:0] {
    FQ_CTRL_IDLE,
    FQ_CTRL_ON,
    FQ_ACD_AW_REQ,
    FQ_ACD_W_DATA,
    FQ_PTW_AW_REQ,
    FQ_PTW_W_DATA,
    FQ_CDW_AW_REQ,
    FQ_CDW_W_DATA,
    FQ_B_RESP,
    FQ_CTRL_ERROR_HOLD,
    FQ_CTRL_RFIFO_RESET
    } fq_ctrl_cs,fq_ctrl_ns;

    //----------------------------
    //#  IOMMU Fault Queue Structs
    //----------------------------

    typedef struct packed {
        logic [63:0]    iotval2;
        logic [63:0]    iotval;
        logic [31:0]    reserved;
        logic [31:0]    custom;
        logic [63:0]    req;
    } fq_entry_t;


    logic [3:0]             fq_csr;
    logic                   fq_en;
    logic                   fq_en_d;
    logic                   fq_on;
    logic                   fq_ie;
    logic                   fq_mf_clr;
    logic                   fq_of_clr;

    logic                   fq_busy;
    logic                   fq_mf;
    logic                   fq_of;
    logic                   fq_msi_int;
    logic                   iommu_fip_en;

    // Physical pointer to access memory
    logic [255:0]           fq_wdata;
    logic [RISCV_PLEN-1:0]  fq_pptr_q;
    logic [31:0]            fq_tail;
    // To mask the input tail index according to the size of the CQ
    logic [31:0]            masked_tail;
    logic [31:0]            masked_head;

    fq_entry_t              fq_entry_q;

    logic                   fq_rfifo_empty;
    logic                   fq_acd_rfifo_empty;
    logic                   fq_acd_rfifo_full;
    logic                   fq_acd_rfifo_ren;
    logic [255:0]           fq_acd_rfifo_dout;
    logic                   fq_cdw_rfifo_empty;
    logic                   fq_cdw_rfifo_full;
    logic                   fq_cdw_rfifo_ren;
    logic [255:0]           fq_cdw_rfifo_dout;
    logic                   fq_ptw_rfifo_empty;
    logic                   fq_ptw_rfifo_full;
    logic                   fq_ptw_rfifo_ren;
    logic [255:0]           fq_ptw_rfifo_dout;

    logic                   fq_rx_en;
    logic [1:0]             fq_rfifo_flush_cnt;
    logic                   fq_rfifo_rstn_pre;
    logic                   fq_rfifo_rstn;  

    logic                   fq_mf_clr_d;
    logic                   fq_of_clr_d;
    logic                   iommu_fip_clr;

    logic [43:0]            iommu_fqb_ppn;
    logic [4:0]             iommu_fqb_size;

////////**********************************************************************************************************///////
////////fq sync fifo and AXI interface
////////**********************************************************************************************************///////      
// Backpressure fault sources only while FQ is accepting records.
assign fq_acd_ready_o = fq_rx_en? !fq_acd_rfifo_full : 1'b1;
assign fq_cdw_ready_o = fq_rx_en? !fq_cdw_rfifo_full : 1'b1;
assign fq_ptw_ready_o = fq_rx_en? !fq_ptw_rfifo_full : 1'b1;

assign fq_rx_en = fq_en && (fq_ctrl_cs inside {[FQ_CTRL_ON:FQ_B_RESP]}) &&
                        !((fq_ctrl_cs == FQ_CTRL_ON) && !fq_rfifo_empty && (masked_tail == masked_head)) &&
                        !((fq_ctrl_cs == FQ_B_RESP) && fq_bvalid_i && (fq_bresp_i != RESP_OKAY));

atd_sync_fifo
    #(
    .FIFO_WID       (256),
    .FIFO_DEPTH_WID (4),
    .FIFO_DEPTH     (16),
    .REG_OUT        (0)
    )
u0_fq_acd_rfifo(
           .clk       (iommu_clk),
           .rstn      (fq_rfifo_rstn),
           .wen       (fq_acd_valid_i && !fq_acd_rfifo_full),
           .ren       (fq_acd_rfifo_ren ),
           .din       (fq_acd_record_i),
           .dout      (fq_acd_rfifo_dout),
           .full      (fq_acd_rfifo_full),
           .empty     (fq_acd_rfifo_empty)
   );

atd_sync_fifo
    #(
    .FIFO_WID       (256),
    .FIFO_DEPTH_WID (4),
    .FIFO_DEPTH     (16),
    .REG_OUT        (0)
    )
u1_fq_cdw_rfifo(
           .clk       (iommu_clk),
           .rstn      (fq_rfifo_rstn),
           .wen       (fq_cdw_valid_i && !fq_cdw_rfifo_full),
           .ren       (fq_cdw_rfifo_ren ),
           .din       (fq_cdw_record_i),
           .dout      (fq_cdw_rfifo_dout),
           .full      (fq_cdw_rfifo_full),
           .empty     (fq_cdw_rfifo_empty)
   );

atd_sync_fifo
    #(
    .FIFO_WID       (256),
    .FIFO_DEPTH_WID (4),
    .FIFO_DEPTH     (16),
    .REG_OUT        (0)
    )
u2_fq_ptw_rfifo(
           .clk       (iommu_clk),
           .rstn      (fq_rfifo_rstn),
           .wen       (fq_ptw_valid_i && !fq_ptw_rfifo_full),
           .ren       (fq_ptw_rfifo_ren ),
           .din       (fq_ptw_record_i),
           .dout      (fq_ptw_rfifo_dout),
           .full      (fq_ptw_rfifo_full),
           .empty     (fq_ptw_rfifo_empty)
   );


// Default values
// AXI parameters
// AW
assign fq_awid_o = 4'b0000;
assign fq_awaddr_o = {fq_pptr_q[RISCV_PLEN-1:5],5'd0};
assign fq_awlen_o  = 8'd0;         // FQ records are 32-bytes wide

assign fq_awvalid_o = (fq_ctrl_cs == FQ_ACD_AW_REQ) || (fq_ctrl_cs == FQ_PTW_AW_REQ) || (fq_ctrl_cs == FQ_CDW_AW_REQ);
assign fq_wdata_o = fq_wdata;
// W
// Must be set on each transfer

assign fq_acd_rfifo_ren = (fq_ctrl_cs == FQ_ACD_W_DATA) && fq_wready_i;
assign fq_cdw_rfifo_ren = (fq_ctrl_cs == FQ_CDW_W_DATA) && fq_wready_i;
assign fq_ptw_rfifo_ren = (fq_ctrl_cs == FQ_PTW_W_DATA) && fq_wready_i;

always @(*) begin
    case (fq_ctrl_cs)
        FQ_ACD_W_DATA:
            fq_wdata = fq_acd_rfifo_dout;
        FQ_PTW_W_DATA:
            fq_wdata = fq_ptw_rfifo_dout;
        FQ_CDW_W_DATA:
            fq_wdata = fq_cdw_rfifo_dout;
        default:
            fq_wdata = 256'd0;
    endcase
end

assign fq_wid_o = 4'b0000;
assign fq_wstrb_o = 32'hffff_ffff;
// Must be set in the last transfer
assign fq_wlast_o = fq_wvalid_o;

// Send data through W channel
assign fq_wvalid_o = (fq_ctrl_cs == FQ_ACD_W_DATA) || (fq_ctrl_cs == FQ_CDW_W_DATA) || (fq_ctrl_cs == FQ_PTW_W_DATA);

// B
assign fq_bready_o = ((fq_ctrl_cs == FQ_B_RESP) && fq_bvalid_i);

////////**********************************************************************************************************///////
////////fq csr register input
////////**********************************************************************************************************///////  

//fq input signals register
always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_csr <= 4'd0;
    else
        fq_csr <= iommu_fqcsr_i;
end

//input signals
assign fq_en = fq_csr[0];// CQ active bit. Indicates to SW whether the CQ is active or not
assign fq_ie = fq_csr[1];// CQ interrupt enable bit from cqcsr, handled by SW
assign fq_mf_clr = fq_csr[2];
assign fq_of_clr = fq_csr[3];

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_mf_clr_d <= 1'b0;
    else
        fq_mf_clr_d <= fq_mf_clr;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_of_clr_d <= 1'b0;
    else
        fq_of_clr_d <= fq_of_clr;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        iommu_fip_clr <= 1'b0;
    else
        iommu_fip_clr <= iommu_fip_clr_i;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        iommu_fqb_ppn <= 44'd0;
    else if (fq_en && !fq_en_d)
        iommu_fqb_ppn <= iommu_fqb_ppn_i;
    else
        iommu_fqb_ppn <= iommu_fqb_ppn;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        iommu_fqb_size <= 5'd0;
    else if (fq_en && !fq_en_d)
        iommu_fqb_size <= iommu_fqb_size_i;
    else
        iommu_fqb_size <= iommu_fqb_size;
end


////////**********************************************************************************************************///////
////////fq main fsm
////////**********************************************************************************************************///////

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_en_d <= 1'b0;
    else
        fq_en_d <= fq_en;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_ctrl_cs <= FQ_CTRL_IDLE;
    else
        fq_ctrl_cs <= fq_ctrl_ns;
end

always@(*) begin
    case (fq_ctrl_cs)
        FQ_CTRL_IDLE:
            if (fq_en && !fq_en_d)
                fq_ctrl_ns = FQ_CTRL_RFIFO_RESET;
            else
                fq_ctrl_ns = FQ_CTRL_IDLE;
        FQ_CTRL_ON:
            if (!fq_en)
                fq_ctrl_ns = FQ_CTRL_IDLE;
            else if (!fq_rfifo_empty && (masked_tail == masked_head))
                fq_ctrl_ns = FQ_CTRL_ERROR_HOLD;
            else if (!fq_acd_rfifo_empty)
                fq_ctrl_ns = FQ_ACD_AW_REQ;
            else if (!fq_ptw_rfifo_empty)
                fq_ctrl_ns = FQ_PTW_AW_REQ;
            else if (!fq_cdw_rfifo_empty)
                fq_ctrl_ns = FQ_CDW_AW_REQ;
            else
                fq_ctrl_ns = FQ_CTRL_ON;
        FQ_ACD_AW_REQ:
            if (fq_awready_i)
                fq_ctrl_ns = FQ_ACD_W_DATA;
            else
                fq_ctrl_ns = FQ_ACD_AW_REQ;
        FQ_ACD_W_DATA:
            if (fq_wready_i)
                fq_ctrl_ns = FQ_B_RESP;
            else
                fq_ctrl_ns = FQ_ACD_W_DATA;
        FQ_PTW_AW_REQ:
            if (fq_awready_i)
                fq_ctrl_ns = FQ_PTW_W_DATA;
            else
                fq_ctrl_ns = FQ_PTW_AW_REQ;
        FQ_PTW_W_DATA:
            if (fq_wready_i)
                fq_ctrl_ns = FQ_B_RESP;
            else
                fq_ctrl_ns = FQ_PTW_W_DATA;
        FQ_CDW_AW_REQ:
            if (fq_awready_i)
                fq_ctrl_ns = FQ_CDW_W_DATA;
            else
                fq_ctrl_ns = FQ_CDW_AW_REQ;
        FQ_CDW_W_DATA:
            if (fq_wready_i)
                fq_ctrl_ns = FQ_B_RESP;
            else
                fq_ctrl_ns = FQ_CDW_W_DATA;
        FQ_B_RESP:
            if (!fq_bvalid_i)
                fq_ctrl_ns = FQ_B_RESP;
            else if (!fq_en)
                fq_ctrl_ns = FQ_CTRL_IDLE;
            else if (fq_bresp_i != RESP_OKAY)
                fq_ctrl_ns = FQ_CTRL_ERROR_HOLD;
            else
                fq_ctrl_ns = FQ_CTRL_ON;
        FQ_CTRL_ERROR_HOLD:
            if (!fq_en)
                fq_ctrl_ns = FQ_CTRL_IDLE;
            else if ((fq_mf && (fq_mf_clr && !fq_mf_clr_d)) || (fq_of && (fq_of_clr && !fq_of_clr_d)))
                fq_ctrl_ns = FQ_CTRL_RFIFO_RESET;
            else
                fq_ctrl_ns = FQ_CTRL_ERROR_HOLD;
        FQ_CTRL_RFIFO_RESET:
            if (!fq_en && (fq_rfifo_flush_cnt == 2'd3))
                fq_ctrl_ns = FQ_CTRL_IDLE;
            else if (fq_rfifo_flush_cnt == 2'd3)
                fq_ctrl_ns = FQ_CTRL_ON;
            else
                fq_ctrl_ns = FQ_CTRL_RFIFO_RESET;
        default:
            fq_ctrl_ns = FQ_CTRL_IDLE;
    endcase
end


////////**********************************************************************************************************///////
////////reset rfifo keep 3 clock cycle
////////**********************************************************************************************************///////

always @(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_rfifo_flush_cnt <= 2'd0;
    else if (fq_ctrl_cs == FQ_CTRL_RFIFO_RESET)
        fq_rfifo_flush_cnt <= fq_rfifo_flush_cnt + 1'b1;
    else
        fq_rfifo_flush_cnt <= 2'd0;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_rfifo_rstn_pre <= 1'b0;
    else if ((fq_ctrl_cs == FQ_CTRL_RFIFO_RESET) && (fq_rfifo_flush_cnt == 2'd0))
        fq_rfifo_rstn_pre <= 1'b0;
    else
        fq_rfifo_rstn_pre <= 1'b1;
end

atd_sync2_rstn u_fq_fifo_reset_sync(
    .clk   (iommu_clk),
    .rst_n (fq_rfifo_rstn_pre),
    .so    (fq_rfifo_rstn)
);

////////**********************************************************************************************************///////
////////fq address and memory ring management
////////**********************************************************************************************************///////

assign fq_rfifo_empty = fq_acd_rfifo_empty && fq_ptw_rfifo_empty && fq_cdw_rfifo_empty;

//assign  error_vector = (fq_mf_i | fq_of_i);
assign masked_tail = fq_tail & ~({32{1'b1}} << (iommu_fqb_size + 6'd1));
assign masked_head = (iommu_fqh_i - 1) & ~({32{1'b1}} << (iommu_fqb_size + 6'd1));


always @(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_pptr_q <= 'd0;
    else if (((fq_ctrl_cs == FQ_CTRL_ON) && fq_en) && !fq_rfifo_empty && (masked_tail != masked_head))
        fq_pptr_q <= ({iommu_fqb_ppn, 12'b0}) + ({19'd0, masked_tail, 5'b0});
    else
        fq_pptr_q <= fq_pptr_q;
end

assign iommu_fqt_o = fq_tail;

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_tail <= RO_REG_FQT;
    else if ((fq_ctrl_cs == FQ_CTRL_IDLE) && (fq_en && !fq_en_d))
        fq_tail <= RO_REG_FQT;
    else if ((fq_ctrl_cs == FQ_B_RESP) && fq_bvalid_i && (fq_bresp_i != RESP_OKAY))
        fq_tail <= fq_tail;
    else if ((fq_ctrl_cs == FQ_B_RESP) && fq_bvalid_i)
        fq_tail <= (fq_tail + 1'b1) & ~({32{1'b1}} << (iommu_fqb_size + 6'd1));    // Increment fqt
    else
        fq_tail <= fq_tail;
end

////////**********************************************************************************************************///////
////////fq fqcsr register output
////////**********************************************************************************************************///////

assign iommu_fqcsr_o = {fq_busy, fq_on, fq_of, fq_mf};

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_busy <= 1'b0;    
    else if ((fq_ctrl_cs == FQ_CTRL_IDLE) && (fq_en && !fq_en_d) ||
             (fq_ctrl_cs == FQ_CTRL_RFIFO_RESET) || 
             ((fq_ctrl_cs == FQ_CTRL_ERROR_HOLD) && ((fq_mf && (fq_mf_clr && !fq_mf_clr_d)) || (fq_of && (fq_of_clr && !fq_of_clr_d)))) ||
             (!fq_en && (fq_ctrl_cs != FQ_CTRL_IDLE)))
        fq_busy <= 1'b1;
    else
        fq_busy <= 1'b0;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_on <= 1'b0;
    else if (fq_en && (fq_ctrl_cs == FQ_CTRL_ON))
        fq_on <= 1'b1;
    else if (!fq_en && (fq_ctrl_cs == FQ_CTRL_IDLE))
        fq_on <= 1'b0;
    else
        fq_on <= fq_on;
end

always @(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_of <= 1'b0;
    else if ((fq_ctrl_cs == FQ_CTRL_IDLE) && (fq_en && !fq_en_d))
        fq_of <= 1'b0;
    else if (((fq_ctrl_cs == FQ_CTRL_ON) && fq_en) && (!fq_rfifo_empty && (masked_tail == masked_head)))
        fq_of <= 1'b1;  
    else if (fq_of && (fq_of_clr && !fq_of_clr_d))
        fq_of <= 1'b0;
    else
        fq_of <= fq_of;
end

always @(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_mf <= 1'b0;
    else if ((fq_ctrl_cs == FQ_CTRL_IDLE) && (fq_en && !fq_en_d))
        fq_mf <= 1'b0;
    else if ((fq_ctrl_cs == FQ_B_RESP) && fq_bvalid_i && (fq_bresp_i != RESP_OKAY))
        fq_mf <= 1'b1;
    else if (fq_mf && (fq_mf_clr && !fq_mf_clr_d))
        fq_mf <= 1'b0;
    else
        fq_mf <= fq_mf;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        fq_msi_int <= 1'b0;
    else if (((fq_ctrl_cs == FQ_CTRL_IDLE) && (fq_en && !fq_en_d)))
        fq_msi_int <= 1'b0;
    else if (fq_ie && (fq_ctrl_cs == FQ_B_RESP) && fq_bvalid_i && (fq_bresp_i == RESP_OKAY))
        fq_msi_int <= 1'b1;
    else if ((iommu_fip_clr_i && !iommu_fip_clr) && iommu_fip_en)
        fq_msi_int <= 1'b0;
    else
        fq_msi_int <= fq_msi_int;
end

 // To set fip bit in ipsr register if a fault occurs and fq_ie is set
assign iommu_fip_en_o = iommu_fip_en;

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        iommu_fip_en <= 1'b0;
    else if ((iommu_fip_clr_i && !iommu_fip_clr))
        iommu_fip_en <= 1'b0;
    else if (!((fq_ctrl_cs == FQ_CTRL_IDLE) && fq_en && !fq_en_d) &&  //Prevent old events setting FIP when enable fq_en
             fq_ie && (fq_mf || fq_of || fq_msi_int))
        iommu_fip_en <= 1'b1;
    else
        iommu_fip_en <= iommu_fip_en;
end

endmodule
