# Sun et al. (2025) CESM_LCZ 复现对照（UCFormer 六城）

论文：Sun, Y., Oleson, K. W., Zhao, L., … Zheng, Z. (2025). *Enhancing Global-Scale Urban Land Cover Representation Using Local Climate Zones in the Community Earth System Model*. JAMES.  
代码：[envdes/code_CESM_LCZ](https://github.com/envdes/code_CESM_LCZ)

本仓库 UCFormer 六城模拟在 **框架上对标 Sun 的 CESM_LCZ 方案**，forcing 与站点选择与论文验证试验不同（见下表）。

---

## 1. Sun 论文 CESM_LCZ 核心设置

| 项目 | Sun et al. (2025) | 本仓库（当前） |
|------|-------------------|----------------|
| 模式 | CLMU + LCZ modular (`use_lcz = .true.`) | 同左 |
| 城市 landunit | **10 个 built LCZ** (`numurbl=10`) | 同左 |
| 垂直层 | **`nlevurb = 5`** | SourceMods `clm_varpar.F90` |
| Compset | `2000_DATM%1PT CLM50%SP ...` | 同左 |
| 物理参数表 | **Table A3**（BASE/SENS 全表；验证试验形态/反照率用 PLUMBER） | **`c240929cesm` = 全 Table A3** |
| LCZ 面积 | 100 m 全球 LCZ 图 + 500 m 统计（PLUMBER） | **`CITY_LCZ_TABLE`**（UCFormer 基准） |
| Forcing | 塔观测 / ERA5 | **DATM SSP370（2015–2054）** |
| T_BUILDING_MAX | `stream_fldfilename_urbantv` 时变流 | 已配置 |
| 初始化 | cold start + spin-up（验证） | **cold start，2015–2054** |

---

## 2. Surface 文件（Table A3）

生成脚本（默认 `--table-a3`）：

```bash
python3 1_input/surface_input/build_city_lcz_surface.py --city London --table-a3
# 或六城批量：
python3 1_input/surface_input/batch_build_surfaces_table_a3.py
```

输出：

```text
1_input/surface_input/case_cesm_lcz/surfdata_1x1_{City}_detailed_simyr2000_c240929cesm.nc
```

每类 LCZ 独立参数（示例楼高 m）：  
LCZ1=37.5, LCZ2=17.5, LCZ3=6.5, LCZ4=37.5, LCZ5=17.5, LCZ6=6.5, LCZ7=3.0, LCZ8=6.5, LCZ9=6.5, LCZ10=10.0

参数来源：`1_input/surface_input/cesm_lcz_table_a3.py`（与 `BASE.ipynb` / Table A3 一致）。

---

## 3. Case 必备 namelist（`user_nl_clm`）

与 Sun `UK-Kin_cesmlcz.sh` 对齐的最小集合：

```fortran
fsurdat = '.../surfdata_1x1_{City}_detailed_simyr2000_c240929cesm.nc'
use_lcz = .true.
stream_fldfilename_urbantv = '.../CTSM52_tbuildmax_OlesonFeddema_2020_0.9x1.25_simyr1849-2106_c240509.nc'
stream_year_first_urbantv = 2015
stream_year_last_urbantv = 2054
model_year_align_urbantv = 2015
```

由 `prepare_table_a3_coldstart_resubmit.sh` 自动写入六城 case。

---

## 4. 一键：重建 surface + 准备 case + 提交

```bash
cd /mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/clmu_lcz

# surface + prepare + sbatch 六城
bash run_table_a3_rebuild_and_submit.sh

# 仅重提（case 已准备好时）
for c in London_lcz Newyork_lcz shanghai_lcz Singapore_lcz SaoP_lcz Rome_lcz; do
  sbatch "/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/cesm_cases/${c}/submit_csf3.sh"
done
```

Cold start 要求 `run/drv_in` 中：

```fortran
start_type = "startup"
start_ymd = 20150101
stop_n = 40
```

且 `run/` 下需有完整 `datm_in`, `lnd_in`, `drv_in` 等（勿只保留部分 namelist）。

---

## 5. 写论文 Methods 建议表述

> LCZ-CLMU 单点试验采用 Sun et al. (2025) 的 **CESM_LCZ** 框架：`use_lcz=.true.`，10 个 built LCZ landunit，城市物理参数来自 **Table A3**（`c240929cesm` surfdata）。各城 LCZ1–10 面积比例采用 UCFormer 基准表（非 PLUMBER 500 m 栅格统计）。大气 forcing 为 SSP370 DATM 单点驱动（2015–2054），与 Sun 文塔点验证 forcing 不同。

---

## 6. 与 Sun **验证试验**（非 BASE）的差异说明

Sun Table 3 脚注：验证试验中 **形态参数与反照率** 用 Urban-PLUMBER 站点值（10 类 LCZ 相同），**热参数** 用 Table A3。  
本仓库采用 **全 Table A3**（同 Sun **BASE/SENS** 敏感性试验），楼高/峡谷比等 **按 LCZ 类区分**——这是更完整的 CESM_LCZ 参数表用法。

若需严格复现 **验证试验** 形态处理方式，可在 surface 生成时增加 `--pct-only` 并单独从站点表写入形态/反照率（当前未启用）。

---

## 7. Table A3 跑完后重建 1h 训练 parquet

CLMU 六城 2015–2054 cold start 全部完成后：

```bash
cd /mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/clmu_lcz

# 仅检查 h0 是否齐全
VERIFY_ONLY=1 bash rebuild_table_a3_lczformer_1h_chain.sh

# 完整链路：verify → 更新 surf_path → 1h NC → parquet
bash rebuild_table_a3_lczformer_1h_chain.sh

# 重建后顺带提交 GPU smoke train
RUN_SMOKE_TRAIN=1 bash rebuild_table_a3_lczformer_1h_chain.sh
```

调用链对应脚本：

| 步骤 | 脚本 |
|------|------|
| 1 | `code_UCformer/main/verify_clmu_h0_complete.py` |
| 2 | `code_UCformer/main/update_lczformer_metadata_table_a3.py` |
| 3 | `code_UCformer/main/rebuild_lczformer_1h_dataset.py` |
| 4 | `code_UCformer/main/build_lczformer_1h_parquet_from_h0.py` |
| 5（可选） | `code_UCformer/jobs_1h/smoke_ucformer_cross_attn_v3_pe_gpu.sbatch` |

正式训练：

```bash
sbatch /mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/code_UCformer/jobs_1h/train_test_ucformer_cross_attn_v3_pe_1h.sbatch
sbatch /mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/code_UCformer/jobs_1h/train_all_methods_table_a3_ready.sbatch
```
