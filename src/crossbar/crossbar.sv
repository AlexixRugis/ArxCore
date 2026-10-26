// Crossbar M master -> N slave (+ встроенный error-slave для адресов вне карты).
// Правила (упрощают маршрутизацию ответов без id-reorder):
//  1) master держит запросы только к одному slave, пока у него есть незавершённые;
//  2) slave обслуживает одного master, пока у него есть незавершённые запросы;
//  3) выбор master на свободный slave: round-robin.
module crossbar
  import mem_map_pkg::*;
#(
    parameter int unsigned M          = 2,
    parameter int unsigned N          = 3,
    parameter int unsigned MAX_OUT    = 4,
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned XLEN       = 32,
    parameter int unsigned ID_WIDTH   = 4,
    parameter region_vec_t BASES      = '0,
    parameter region_vec_t MASKS      = '0
) (
    input  logic       clk,
    input  logic       rst_n,

    mem_req_if.slave   mst_req  [M],
    mem_resp_if.master mst_resp [M],

    mem_req_if.master  slv_req  [N],
    mem_resp_if.slave  slv_resp [N]
);

  localparam int NS    = N + 1;               // + error-slave с индексом N
  localparam int SEL_W = $clog2(NS);
  localparam int M_W   = (M > 1) ? $clog2(M) : 1;
  localparam int CNT_W = $clog2(MAX_OUT + 1);

  // ---------------- master-сторона (плоские массивы) ----------------
  logic [M-1:0]          mq_valid, mq_ready, mr_valid, mr_ready;
  logic [ID_WIDTH-1:0]   mq_id [M];
  logic [ADDR_WIDTH-1:0] mq_addr [M];
  logic                  mq_we [M];
  logic [XLEN/8-1:0]     mq_be [M];
  logic [XLEN-1:0]       mq_wdata [M];
  logic [ID_WIDTH-1:0]   mr_id [M];
  logic                  mr_we [M], mr_err [M];
  logic [XLEN-1:0]       mr_rdata [M];

  // Quartus Standard не поддерживает объявление genvar в заголовке for
  genvar gm, gn;

  generate
    for (gm = 0; gm < M; gm++) begin : g_m
      assign mq_valid[gm]       = mst_req[gm].valid;
      assign mq_id[gm]          = mst_req[gm].id;
      assign mq_addr[gm]        = mst_req[gm].addr;
      assign mq_we[gm]          = mst_req[gm].we;
      assign mq_be[gm]          = mst_req[gm].be;
      assign mq_wdata[gm]       = mst_req[gm].wdata;
      assign mst_req[gm].ready    = mq_ready[gm];

      assign mst_resp[gm].valid   = mr_valid[gm];
      assign mst_resp[gm].id      = mr_id[gm];
      assign mst_resp[gm].we      = mr_we[gm];
      assign mst_resp[gm].error   = mr_err[gm];
      assign mst_resp[gm].rdata   = mr_rdata[gm];
      assign mr_ready[gm]       = mst_resp[gm].ready;
    end
  endgenerate

  // ---------------- slave-сторона (+ error-slave) ----------------
  logic [NS-1:0]         sq_valid, sq_ready, sr_valid, sr_ready;
  logic [ID_WIDTH-1:0]   sq_id [NS];
  logic [ADDR_WIDTH-1:0] sq_addr [NS];
  logic                  sq_we [NS];
  logic [XLEN/8-1:0]     sq_be [NS];
  logic [XLEN-1:0]       sq_wdata [NS];
  logic [ID_WIDTH-1:0]   sr_id [NS];
  logic                  sr_we [NS], sr_err [NS];
  logic [XLEN-1:0]       sr_rdata [NS];

  logic                  err_valid_q, err_we_q;
  logic [ID_WIDTH-1:0]   err_id_q;

  generate
    for (gn = 0; gn < N; gn++) begin : g_s
      assign slv_req[gn].valid    = sq_valid[gn];
      assign slv_req[gn].id       = sq_id[gn];
      assign slv_req[gn].addr     = sq_addr[gn];
      assign slv_req[gn].we       = sq_we[gn];
      assign slv_req[gn].be       = sq_be[gn];
      assign slv_req[gn].wdata    = sq_wdata[gn];
      assign sq_ready[gn]       = slv_req[gn].ready;

      assign sr_valid[gn]       = slv_resp[gn].valid;
      assign sr_id[gn]          = slv_resp[gn].id;
      assign sr_we[gn]          = slv_resp[gn].we;
      assign sr_err[gn]         = slv_resp[gn].error;
      assign sr_rdata[gn]       = slv_resp[gn].rdata;
      assign slv_resp[gn].ready   = sr_ready[gn];
    end
  endgenerate

  assign sq_ready[N] = !err_valid_q;
  assign sr_valid[N] = err_valid_q;
  assign sr_id[N]    = err_id_q;
  assign sr_we[N]    = err_we_q;
  assign sr_err[N]   = 1'b1;
  assign sr_rdata[N] = '0;

  // ---------------- состояние ----------------
  logic [CNT_W-1:0] mcnt_q [M];
  logic [SEL_W-1:0] mcur_q [M];
  logic [CNT_W-1:0] scnt_q [NS];
  logic [M_W-1:0]   sowner_q [NS];
  logic [M_W-1:0]   rr_q [NS];

  // ---------------- декодирование и арбитраж ----------------
  logic [SEL_W-1:0] msel [M];
  logic [M-1:0]     ord_ok;
  logic [M-1:0]     want [NS];
  logic [M-1:0]     gnt  [NS];
  logic [M_W-1:0]   gidx [NS];

  always_comb begin
    for (int m = 0; m < M; m++) begin
      msel[m]   = SEL_W'(region_lookup(32'(mq_addr[m]), BASES, MASKS, N));
      ord_ok[m] = (mcnt_q[m] == 0 || mcur_q[m] == msel[m]) && (mcnt_q[m] != CNT_W'(MAX_OUT));
    end
  end

  always_comb begin
    int unsigned idx;
    logic        found;
    for (int n = 0; n < NS; n++) begin
      for (int m = 0; m < M; m++)
        want[n][m] = mq_valid[m] && ord_ok[m] && (int'(msel[m]) == n);

      gnt[n]  = '0;
      gidx[n] = '0;
      found   = 1'b0;
      idx     = 0;
      if (scnt_q[n] != 0) begin
        if (scnt_q[n] != CNT_W'(MAX_OUT) && want[n][sowner_q[n]]) begin
          gnt[n][sowner_q[n]] = 1'b1;
          gidx[n]             = sowner_q[n];
        end
      end else begin
        for (int k = 0; k < M; k++) begin
          idx = (int'(rr_q[n]) + k) % M;
          if (!found && want[n][idx]) begin
            gnt[n][idx] = 1'b1;
            gidx[n]     = M_W'(idx);
            found       = 1'b1;
          end
        end
      end
    end
  end

  // запрос master -> slave
  always_comb begin
    for (int n = 0; n < NS; n++) begin
      sq_valid[n] = |gnt[n];
      sq_id[n]    = mq_id[gidx[n]];
      sq_addr[n]  = mq_addr[gidx[n]];
      sq_we[n]    = mq_we[gidx[n]];
      sq_be[n]    = mq_be[gidx[n]];
      sq_wdata[n] = mq_wdata[gidx[n]];
    end
    for (int m = 0; m < M; m++) begin
      mq_ready[m] = 1'b0;
      for (int n = 0; n < NS; n++)
        if (gnt[n][m] && sq_ready[n]) mq_ready[m] = 1'b1;
    end
  end

  // ответ slave -> master-владелец
  always_comb begin
    for (int m = 0; m < M; m++) begin
      mr_valid[m] = 1'b0;
      mr_id[m]    = '0;
      mr_we[m]    = 1'b0;
      mr_err[m]   = 1'b0;
      mr_rdata[m] = '0;
      for (int n = 0; n < NS; n++)
        if (sr_valid[n] && scnt_q[n] != 0 && int'(sowner_q[n]) == m) begin
          mr_valid[m] = 1'b1;
          mr_id[m]    = sr_id[n];
          mr_we[m]    = sr_we[n];
          mr_err[m]   = sr_err[n];
          mr_rdata[m] = sr_rdata[n];
        end
    end
    for (int n = 0; n < NS; n++)
      sr_ready[n] = (scnt_q[n] != 0) && mr_ready[sowner_q[n]];
  end

  // ---------------- обновление счётчиков ----------------
  logic [NS-1:0] sfire, rfire;
  logic [M-1:0]  mfire_q, mfire_r;
  always_comb begin
    sfire   = sq_valid & sq_ready;
    rfire   = sr_valid & sr_ready;
    mfire_q = mq_valid & mq_ready;
    mfire_r = mr_valid & mr_ready;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int m = 0; m < M; m++) begin mcnt_q[m] <= '0; mcur_q[m] <= '0; end
      for (int n = 0; n < NS; n++) begin scnt_q[n] <= '0; sowner_q[n] <= '0; rr_q[n] <= '0; end
      err_valid_q <= 1'b0;
      err_id_q    <= '0;
      err_we_q    <= 1'b0;
    end else begin
      for (int m = 0; m < M; m++) begin
        mcnt_q[m] <= mcnt_q[m] + CNT_W'(mfire_q[m]) - CNT_W'(mfire_r[m]);
        if (mfire_q[m]) mcur_q[m] <= msel[m];
      end
      for (int n = 0; n < NS; n++) begin
        scnt_q[n] <= scnt_q[n] + CNT_W'(sfire[n]) - CNT_W'(rfire[n]);
        if (sfire[n]) begin
          if (scnt_q[n] == 0) sowner_q[n] <= gidx[n];
          rr_q[n] <= M_W'((int'(gidx[n]) + 1) % M);
        end
      end
      if (sfire[N]) begin
        err_valid_q <= 1'b1;
        err_id_q    <= sq_id[N];
        err_we_q    <= sq_we[N];
      end else if (rfire[N]) begin
        err_valid_q <= 1'b0;
      end
    end
  end

endmodule