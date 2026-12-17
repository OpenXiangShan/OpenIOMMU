// DTI-ATSv1, one PCIe root port, 64-bit DTI transport.
module iommu_tr_bypass(
    input                       iommu_clk,
    input                       iommu_rstn,
    input                       hw_bypass_en_i,

    input                       iommu_tr_rvalid_i,
    output                      iommu_tr_rready_o,
    input  [63:0]               iommu_tr_rdata_i,
    input  [7:0]                iommu_tr_rstrb_i,
    input  [7:0]                iommu_tr_rkeep_i,
    input                       iommu_tr_rlast_i,
    input  [3:0]                iommu_tr_rid_i,

    output                      iommu_tr_tvalid_o,
    input                       iommu_tr_tready_i,
    output [63:0]               iommu_tr_tdata_o,
    output [7:0]                iommu_tr_tstrb_o,
    output [7:0]                iommu_tr_tkeep_o,
    output                      iommu_tr_tlast_o,
    output [3:0]                iommu_tr_tid_o,

    output                      atd_r2t_rvalid_o,
    input                       atd_r2t_rready_i,
    output [63:0]               atd_r2t_rdata_o,
    output [7:0]                atd_r2t_rstrb_o,
    output [7:0]                atd_r2t_rkeep_o,
    output                      atd_r2t_rlast_o,
    output [3:0]                atd_r2t_rid_o,

    input                       atd_t2r_tvalid_i,
    output                      atd_t2r_tready_o,
    input  [63:0]               atd_t2r_tdata_i,
    input  [7:0]                atd_t2r_tstrb_i,
    input  [7:0]                atd_t2r_tkeep_i,
    input                       atd_t2r_tlast_i,
    input  [3:0]                atd_t2r_tid_i
);
     
    localparam  logic   [3:0]   DTI_ATSv1           = 4'b0000;
    localparam  logic   [3:0]   DTI_ATSv2           = 4'b0001;
    localparam  logic   [3:0]   DTI_ATSv3           = 4'b0010;
    localparam  logic           CONDIS_SUP_PRI      = 1'b0;
    localparam  logic   [3:0]   DTI_ATSv1_OAS       = 4'b0010;//1TB
    localparam  logic           RESP_UNTRANSLATED   = 1'b1;
    localparam  logic           RESP_BYPASS         = 1'b1;
    localparam  logic   [3:0]   RESP_TRANS_RNG      = 4'b0010;//1TB
 
    localparam [3:0] CONDIS_REQ     = 4'h0;
    localparam [3:0] CONDIS_ACK     = 4'h0;
    localparam [3:0] TRANS_FAULT    = 4'h1;
    localparam [3:0] TRANS_REQ      = 4'h2;
    localparam [3:0] TRANS_RESP     = 4'h2;


    enum logic [2:0] {
        ATS_TR_IDLE,
        ATS_TR_CONDIS_ACK,
        ATS_TR_REQ_FIRST,
        ATS_TR_REQ_SECOND,
        ATS_TR_REQ_LAST,
        ATS_TR_RESP,
        ATS_TR_RESP_LAST,
        ATS_TR_RESP_FAULT
        } ats_tr_cs, ats_tr_ns;

    logic                           hw_bypass_en;
    logic                           hw_bypass_en_lock;
    logic                           ats_tr_connected;
    logic                           ats_tr_condis;
    logic                           ats_tr_req;
    logic   [7:0]                   ats_req_trans_id;
    logic                           ats_req_allow_w;
    logic   [7:0]                   ats_resp_tok;
    logic                           iommu_tr_rready;
    logic                           ats_r2t_rready;
    logic                           ats_t2r_tlast;
    logic   [63:0]                  ats_t2r_tdata;
    logic   [7:0]                   ats_t2r_tstrb;
    logic   [7:0]                   ats_t2r_tkeep;
    logic   [3:0]                   ats_t2r_tid;

    logic   [3:0]                   m_msg_type;
    logic                           state;
    logic                           protocol;
    logic   [3:0]                   vertion;
//    logic   [7:0]                   tok_trans_req;
    logic                           no_trans;
    logic                           ats_t2r_tvalid;
    logic                           ats_t2r_end;

assign m_msg_type = iommu_tr_rdata_i[3:0];
assign state = iommu_tr_rdata_i[4];
assign protocol = iommu_tr_rdata_i[5];
assign vertion = iommu_tr_rdata_i[11:8];
//assign tok_trans_req = iommu_tr_rdata_i[19:12];
assign no_trans = iommu_tr_rdata_i[24];


// Use the configured path for the first beat and retain it through the reply.
assign hw_bypass_en = (ats_tr_cs == ATS_TR_IDLE) ? hw_bypass_en_i : hw_bypass_en_lock;

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (~iommu_rstn) 
        hw_bypass_en_lock <= 1'b0;
    else if (ats_tr_cs == ATS_TR_IDLE)
        hw_bypass_en_lock <= hw_bypass_en_i;
    else
        hw_bypass_en_lock <= hw_bypass_en_lock;
end

assign ats_tr_condis = ((ats_tr_cs == ATS_TR_IDLE) || (ats_tr_cs == ATS_TR_REQ_FIRST)) &&
                       iommu_tr_rvalid_i && iommu_tr_rready && iommu_tr_rlast_i &&
                       (m_msg_type == CONDIS_REQ) && protocol;
assign ats_tr_req = (ats_tr_cs == ATS_TR_REQ_FIRST) && iommu_tr_rvalid_i &&
                    iommu_tr_rready && !iommu_tr_rlast_i &&
                    (m_msg_type == TRANS_REQ) && iommu_tr_rdata_i[16];

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_tr_connected <= 1'b0;
    else if (ats_tr_condis)
        ats_tr_connected <= state;
    else
        ats_tr_connected <= ats_tr_connected;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if(~iommu_rstn)
        ats_req_trans_id <= 8'd0;
    else if(ats_tr_req)
        ats_req_trans_id <= iommu_tr_rdata_i[15:8];
    else
        ats_req_trans_id <= ats_req_trans_id;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if(~iommu_rstn)
        ats_req_allow_w  <= 1'b0;
    else if(ats_tr_req)
        ats_req_allow_w  <= ~iommu_tr_rdata_i[19];
    else
        ats_req_allow_w  <= ats_req_allow_w;
end

//it is used to fill condis_ack
//only when !no_trans || DTI_ATSv1,trans_req is cnt,else rsv.
//always@(posedge iommu_clk or negedge iommu_rstn) begin
//    if (!iommu_rstn)
//        ats_resp_tok <= 8'd0;
//    else if (ats_tr_condis && (!no_trans || (vertion == DTI_ATSv1)))
//        ats_resp_tok <= tok_trans_req + 1'b1;
//    else
//        ats_resp_tok <= ats_resp_tok;
//end

assign ats_resp_tok = 8'd0;

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_tr_cs <= ATS_TR_IDLE;
    else
        ats_tr_cs <= ats_tr_ns;
end


always@(*) begin
    case (ats_tr_cs)
        ATS_TR_IDLE:
            if (hw_bypass_en && ats_tr_condis)
                ats_tr_ns = ATS_TR_CONDIS_ACK;
            else if (ats_tr_connected && hw_bypass_en)
                ats_tr_ns = ATS_TR_REQ_FIRST;
            else
                ats_tr_ns = ATS_TR_IDLE;
        ATS_TR_CONDIS_ACK:
            if (iommu_tr_tready_i)
                ats_tr_ns = ATS_TR_IDLE;
            else
                ats_tr_ns = ATS_TR_CONDIS_ACK;
        ATS_TR_REQ_FIRST:
            if (ats_tr_condis)
                ats_tr_ns = ATS_TR_CONDIS_ACK;
            else if (ats_tr_req)
                ats_tr_ns = ATS_TR_REQ_SECOND;
            else if (!hw_bypass_en_i)
                ats_tr_ns = ATS_TR_IDLE;
            else
                ats_tr_ns = ATS_TR_REQ_FIRST;
        ATS_TR_REQ_SECOND:
            if (iommu_tr_rvalid_i && iommu_tr_rready)
                ats_tr_ns = iommu_tr_rlast_i ? ATS_TR_IDLE : ATS_TR_REQ_LAST;
            else
                ats_tr_ns = ATS_TR_REQ_SECOND;
        ATS_TR_REQ_LAST:
            if (iommu_tr_rvalid_i && iommu_tr_rlast_i && iommu_tr_rready && (|iommu_tr_rdata_i[31:8]))
                ats_tr_ns = ATS_TR_RESP_FAULT;
            else if (iommu_tr_rvalid_i && iommu_tr_rlast_i && iommu_tr_rready)
                ats_tr_ns = ATS_TR_RESP;
            else
                ats_tr_ns = ATS_TR_REQ_LAST;
        ATS_TR_RESP:
            if (iommu_tr_tready_i)
                ats_tr_ns = ATS_TR_RESP_LAST;
            else
                ats_tr_ns = ATS_TR_RESP;
        ATS_TR_RESP_LAST:
            if (iommu_tr_tready_i && ats_t2r_end)
                ats_tr_ns = ATS_TR_IDLE;
            else
                ats_tr_ns = ATS_TR_RESP_LAST;
        ATS_TR_RESP_FAULT:
            if (iommu_tr_tready_i)
                ats_tr_ns = ATS_TR_IDLE;
            else
                ats_tr_ns = ATS_TR_RESP_FAULT;
        default:
            ats_tr_ns = ATS_TR_IDLE;
    endcase
end

assign ats_t2r_tstrb = ats_t2r_tkeep;
assign ats_t2r_tkeep = ((ats_tr_cs == ATS_TR_CONDIS_ACK) ||
                        (ats_tr_cs == ATS_TR_RESP_FAULT) ||
                        ((ats_tr_cs == ATS_TR_RESP_LAST) && ats_t2r_end))
                       ? 8'h0f : 8'hff;
assign ats_t2r_tid = 4'd0;

always@(*) begin
    if (!iommu_rstn)
        ats_t2r_tvalid = 1'b0;
    else if (ats_tr_cs == ATS_TR_CONDIS_ACK)
        ats_t2r_tvalid = 1'b1;
    else if ((ats_tr_cs == ATS_TR_RESP) || (ats_tr_cs == ATS_TR_RESP_LAST))
        ats_t2r_tvalid = 1'b1;
        else if (ats_tr_cs == ATS_TR_RESP_FAULT)
        ats_t2r_tvalid = 1'b1;
    else
        ats_t2r_tvalid = 1'b0;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_t2r_end <= 1'b0;
    else if ((ats_tr_cs == ATS_TR_RESP_LAST) && iommu_tr_tready_i)
        ats_t2r_end <= ~ats_t2r_end;
    else
        ats_t2r_end <= ats_t2r_end;
end

assign ats_r2t_rready = ((ats_tr_cs == ATS_TR_IDLE) && iommu_tr_rlast_i && (m_msg_type == CONDIS_REQ)) ||
                        ((ats_tr_cs == ATS_TR_REQ_FIRST) && hw_bypass_en_i) || (ats_tr_cs == ATS_TR_REQ_SECOND) ||
                        (ats_tr_cs == ATS_TR_REQ_LAST);
assign iommu_tr_rready   = hw_bypass_en ? ats_r2t_rready : atd_r2t_rready_i;

always@(*) begin
    if (!iommu_rstn)
        ats_t2r_tlast = 1'b0;
    else if (ats_tr_cs == ATS_TR_CONDIS_ACK)
        ats_t2r_tlast = 1'b1;
    else if ((ats_tr_cs == ATS_TR_RESP_LAST) && ats_t2r_end)
        ats_t2r_tlast = 1'b1;
    else if (ats_tr_cs == ATS_TR_RESP_FAULT)
        ats_t2r_tlast = 1'b1;
    else
        ats_t2r_tlast = 1'b0;
end

always@(*) begin
    if (!iommu_rstn)
        ats_t2r_tdata = 64'd0;
    else if (ats_tr_cs == ATS_TR_CONDIS_ACK)
        ats_t2r_tdata = {32'd0,7'd0,DTI_ATSv1_OAS,CONDIS_SUP_PRI,ats_resp_tok,DTI_ATSv1,3'd0,ats_tr_connected,CONDIS_ACK};
    else if (ats_tr_cs == ATS_TR_RESP)
        ats_t2r_tdata = {46'd0, RESP_BYPASS,4'd0,RESP_UNTRANSLATED, ats_req_trans_id, TRANS_RESP};
    else if ((ats_tr_cs == ATS_TR_RESP_LAST) && !ats_t2r_end)
        ats_t2r_tdata = {44'd0,RESP_TRANS_RNG,14'd0,ats_req_allow_w, 1'b1};
    else if ((ats_tr_cs == ATS_TR_RESP_LAST) && ats_t2r_end)
        ats_t2r_tdata = 64'd0;
    else if (ats_tr_cs == ATS_TR_RESP_FAULT)
        ats_t2r_tdata = {52'd0, ats_req_trans_id, TRANS_FAULT};
    else
        ats_t2r_tdata = 64'd0;
end


assign iommu_tr_rready_o = iommu_tr_rready;
assign atd_r2t_rvalid_o = hw_bypass_en ? 1'b0  : iommu_tr_rvalid_i;
assign atd_r2t_rdata_o  = hw_bypass_en ? 64'd0 : iommu_tr_rdata_i;
assign atd_r2t_rstrb_o  = hw_bypass_en ? 8'd0  : iommu_tr_rstrb_i;
assign atd_r2t_rkeep_o  = hw_bypass_en ? 8'd0  : iommu_tr_rkeep_i;
assign atd_r2t_rlast_o  = hw_bypass_en ? 1'b0  : iommu_tr_rlast_i;
assign atd_r2t_rid_o    = hw_bypass_en ? 4'd0  : iommu_tr_rid_i;

assign atd_t2r_tready_o  = hw_bypass_en ? 1'b0           : iommu_tr_tready_i;
assign iommu_tr_tvalid_o = hw_bypass_en ? ats_t2r_tvalid : atd_t2r_tvalid_i;
assign iommu_tr_tdata_o  = hw_bypass_en ? ats_t2r_tdata  : atd_t2r_tdata_i;
assign iommu_tr_tstrb_o  = hw_bypass_en ? ats_t2r_tstrb  : atd_t2r_tstrb_i;
assign iommu_tr_tkeep_o  = hw_bypass_en ? ats_t2r_tkeep  : atd_t2r_tkeep_i;
assign iommu_tr_tlast_o  = hw_bypass_en ? ats_t2r_tlast  : atd_t2r_tlast_i;
assign iommu_tr_tid_o    = hw_bypass_en ? ats_t2r_tid    : atd_t2r_tid_i;



endmodule
