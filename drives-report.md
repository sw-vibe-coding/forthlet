# Drives Report — SMART Analysis

**Host:** beast48
**Date:** 2026-12-18
**Source:** `smartctl -a` for /dev/sda, /dev/sdb, /dev/sdc

## Summary

| Device | Model | Size | Age | Wear so far | Remaining life | Real risk |
|---|---|---|---|---|---|---|
| /dev/sda | Crucial BX500 1TB (SATA SSD) | 1.00 TB | ~3,166 POH | **~1%** | **~99%** | Almost none; fix power-loss/CRC issues |
| /dev/sdb | NetApp X438 400GB (SAS SSD, rebadged Samsung) | 400 GB | ~10.5 yrs (made 2016-W19) | **<1%** | **~100%** | Age (electronics/firmware), not endurance |
| /dev/sdc | Seagate ST4000NM0063 4TB (SAS HDD) | 4.00 TB | ~12 yrs (made 2015-W04) | n/a — low wear proxies | Indeterminate | **Age** — past 5-yr design life |

All three drives report healthy: no reallocations or grown defects, no
uncorrectable errors, self-tests passed. Nothing is failing now. The two
SAS drives are simply old; keep verified backups regardless of what SMART
says.

## /dev/sda — Crucial BX500 1TB (SATA SSD)

**Wear so far: ~1% — Remaining: ~99%**

- `Percent_Lifetime_Remain = 99` (attr 202) is the drive's own wear
  gauge: 1% of rated endurance consumed.
- Host writes: `Total_LBAs_Written` 5,029,063,409 × 512 B ≈ **2.6 TB
  written**. The BX500 1TB is rated for 240 TBW, so ~1.07% used — the
  raw math agrees with the attribute.
- `Ave_Block-Erase_Count = 9` → only ~9 P/E cycles on average vs.
  thousands rated for the TLC NAND. Negligible.
- Zero reallocated blocks (attr 5), zero pending ECC (attr 197), reserve
  NAND intact (attr 180).
- Health: `PASSED`. Temperature 31 °C (max recorded 39 °C).

Caveats:

- **`Unexpect_Power_Loss_Ct = 253`** — a lot of unclean power-offs for
  297 power cycles. Check for flaky power, a switch that cuts power, or
  a case that loses contact.
- **`UDMA_CRC_Error_Count = 4`** — interface/CRC blips at some point;
  usually a marginal SATA cable or connection. Reseat or replace the
  cable.

At the current write rate the endurance rating will not be reached in
decades. The realistic limiter on a budget DRAM-less BX500 is firmware /
data-retention quirks, not NAND wear.

## /dev/sdb — NetApp X438 400GB SAS SSD (rebadged Samsung)

**Wear so far: <1% — Remaining: ~100%**

- `Percentage used endurance indicator: 0%` — the standardized,
  trustworthy gauge: less than 1% of rated endurance consumed.
- Lifetime writes only **9.9 GB processed as writes** (~9.9 TB reads at
  ~803 TB processed). It has been a read-heavy drive.
- 0 uncorrected errors, 0 grown defects, 157 start/stop cycles.
- Health: `OK`. Temperature 47 °C (trip at 60 °C) — on the warm side.

The risk here is **age, not wear**: manufactured week 19 of **2016**
(~10.5 years old), 57,877 power-on hours. Endurance is fine; the
electronics/firmware age is what will eventually kill it. Check whether
a NetApp/Samsung firmware update applies (old Samsung SSD firmware had
known issues). Keep backups current.

## /dev/sdc — Seagate ST4000NM0063 4TB SAS HDD

**No standardized wear metric exists for HDDs**, but the proxies are low:

- Load/unload cycles: 18,162 of 300,000 rated (~6%)
- Start/stop cycles: 132 of 10,000 rated (~1%)
- Power-on time: 58,914 h (~6.7 years of runtime)
- **Grown defect list: 0**, zero uncorrected read/write errors
- Background short self-test passed at 52,758 h (most recent: passed)
- Health: `OK`. Temperature 47 °C (trip at 60 °C).

Concerns:

- Manufactured week 4 of **2015** (~12 years old) — well past its 5-year
  enterprise design life, even though total runtime is lower.
- **Non-medium error count: 1,119,184** — large, but these are typically
  benign internal recoveries (seek retries, timeouts), not data errors.
  Still worth watching for growth.
- The billions of "fast ECC" corrected reads in the error counter log
  are normal HDD background noise for this age and workload.

Treat this drive as past design life: the wear numbers look fine, but
12-year-old mechanics fail without warning. Rebuild sources should be
tested, and replacement considered.

## Recommendations

1. **/dev/sda**: reseat/replace the SATA cable (CRC errors); investigate
   the cause of 253 unexpected power losses.
2. **/dev/sdb**: healthy; keep it, but don't trust it as sole storage at
   10.5 years of age.
3. **/dev/sdc**: plan for replacement within the next while; verify
   backups/restores now.
4. Consider running `smartctl -t long` on the SATA SSD and short tests
   on the SAS drives on a schedule, and re-run this report quarterly.
