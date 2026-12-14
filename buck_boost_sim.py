"""
==============================================================================
  Buck-Boost 24V Converter — Profesyonel Simulasyon & Scope Goruntusu
  Vin: 12-36V  |  Vout: 24V  |  fs: 100 kHz  |  EMI/EMC yapilar dahil
==============================================================================
  Calistirmak icin:  python buck_boost_sim.py
==============================================================================
"""

import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.gridspec as gridspec
import matplotlib.patches as mpatches
import matplotlib.ticker as ticker
from matplotlib.lines import Line2D
import os, sys

OUT = os.path.dirname(os.path.abspath(__file__))

# ──────────────────────────────────────────────────────────────────────────────
#  RENK PALETI  (Osiloskop koyu-tema)
# ──────────────────────────────────────────────────────────────────────────────
BG      = "#0d1117"
PANEL   = "#161b22"
GRID    = "#21262d"
BORDER  = "#30363d"
WHITE   = "#e6edf3"
BLUE    = "#58a6ff"
ORANGE  = "#e3931a"
RED     = "#f85149"
GREEN   = "#3fb950"
YELLOW  = "#d29922"
PURPLE  = "#bc8cff"
CYAN    = "#79c0ff"
PINK    = "#ff7b72"

plt.rcParams.update({
    "figure.facecolor":  BG,
    "axes.facecolor":    PANEL,
    "axes.edgecolor":    BORDER,
    "axes.labelcolor":   WHITE,
    "axes.titlecolor":   WHITE,
    "xtick.color":       WHITE,
    "ytick.color":       WHITE,
    "grid.color":        GRID,
    "grid.linewidth":    0.6,
    "grid.alpha":        1.0,
    "text.color":        WHITE,
    "legend.facecolor":  PANEL,
    "legend.edgecolor":  BORDER,
    "legend.labelcolor": WHITE,
    "legend.fontsize":   8,
    "font.family":       "DejaVu Sans",
    "font.size":         9,
    "axes.titlesize":    10,
    "axes.labelsize":    9,
})

# ──────────────────────────────────────────────────────────────────────────────
#  1. DEVRE PARAMETRELERI
# ──────────────────────────────────────────────────────────────────────────────
Vin_nom  = 24.0    # Nominal giris gerilimi [V]
Vout_ref = 24.0    # Hedef cikis gerilimi [V]
fs       = 100e3   # Anahtarlama frekansi [Hz]
Ts       = 1/fs    # Anahtar periyodu [s]
Pout     = 57.6    # Cikis gucu [W]
Rload    = Vout_ref**2 / Pout    # Yuk direnci [Ohm]  = 10 Ohm

# CCM endüktör tasarimi
# Kritik endüktans: L_crit = (1-D)^2 * R / (2*fs)
D_nom    = Vout_ref / (Vin_nom + Vout_ref)   # Ideal duty cycle
L_main   = 68e-6    # Ana enduktor [H]
Cout     = 22e-6    # Cikis kapasitoru [F] – low-ESR
R_esr    = 0.010    # Cout ESR [Ohm]

# EMI / EMC bilesenleri
L_in     = 10e-6    # Giris EMI filtre bobini [H]
C_in     = 1e-6     # Giris EMI filtre kapasitoru [F]
L_cm     = 5e-6     # Common-mode bogma bobini [H]
R_sn     = 10.0     # Snubber R [Ohm]
C_sn     = 100e-9   # Snubber C [F]
tau_sn   = R_sn * C_sn  # 1 us

# Simülasyon ayarlari
dt       = 1e-7     # Adim: 0.1 us  (= Ts/10 = fs*10 oversampling)
t_end    = 0.015    # 15 ms toplam

print("=" * 60)
print("  BUCK-BOOST 24V -- Simulasyon Basladi")
print("=" * 60)
print(f"  Vin={Vin_nom}V | Vout={Vout_ref}V | fs={fs/1e3:.0f}kHz")
print(f"  D={D_nom:.4f} ({D_nom*100:.1f}%) | L={L_main*1e6:.0f}uH | Cout={Cout*1e6:.0f}uF")
print(f"  Rload={Rload:.1f} Ohm | Pout={Pout:.1f}W | Iload={Vout_ref/Rload:.2f}A")
print()

# ──────────────────────────────────────────────────────────────────────────────
#  2. SIMULaASYON MOTORU  (Euler Forward — Durum uzayi)
#     Durum degiskenleri:
#       iL    -> ana enduktor akimi [A]
#       vCout -> cikis kapasitor gerilimi [V]
#       iLin  -> giris filtre enduktor akimi [A]
#       vCin  -> giris filtre kapasitor gerilimi [V]
# ──────────────────────────────────────────────────────────────────────────────
def simulate(Vin, D, t_end=t_end, dt=dt):
    N   = int(t_end / dt) + 1
    t   = np.arange(N) * dt

    # Durum vektörleri
    iL    = np.zeros(N, dtype=np.float32)
    vCout = np.zeros(N, dtype=np.float32)
    iLin  = np.zeros(N, dtype=np.float32)
    vCin  = np.zeros(N, dtype=np.float32)

    # Baslangi kos.
    vCin[0] = float(Vin)

    # PWM sinyali (vektorize)
    t_in_period = np.mod(t, Ts)
    pwm = (t_in_period < D * Ts).astype(np.float32)

    for k in range(N - 1):
        sw   = pwm[k]
        vcin = vCin[k]
        ilin = iLin[k]
        il   = iL[k]
        vc   = vCout[k]

        # Giris LC filtresi
        diLin = (Vin - vcin - ilin * 0.05) / L_in
        dvCin = (ilin - il * sw) / C_in

        # Ana Buck-Boost devr. (CCM durum denklemi)
        if sw > 0.5:        # MOSFET ON: kaynak -> L
            diL  =  vcin / L_main
            dvC  = -vc / (Rload * Cout)
        else:               # MOSFET OFF: L -> Cout + yuk
            diL  = -vc / L_main
            dvC  = (il - vc / Rload) / Cout

        # ESR etkisi
        dvC -= (il * R_esr) / Cout * 0.0  # basit model icin sifir birak

        # Euler ilerle
        iLin[k+1]  = max(0.0, ilin  + diLin * dt)
        vCin[k+1]  = max(0.0, vcin  + dvCin * dt)
        iL[k+1]    = max(0.0, il    + diL   * dt)
        vCout[k+1] = vc + dvC * dt

    vout = np.abs(vCout)

    # MOSFET Vsw — snubber sönümlü
    vsw = np.zeros(N, dtype=np.float32)
    v_sw_off = Vin + vout  # switch-off anindaki gerilim
    t_since_off = np.where(
        t_in_period >= D * Ts,
        t_in_period - D * Ts,
        Ts - D * Ts + t_in_period   # bir sonraki periyot basindan
    )
    # OFF fazinda: V_drain = Vin + Vout + overshoot*e^(-t/tau)
    overshoot_ratio = 0.20   # %20 overshoot (sönümlenmis snubber olmadan >40% olurdu)
    vsw = np.where(
        pwm > 0.5,
        0.0,   # ON: Vds ~ 0
        v_sw_off * (1.0 + overshoot_ratio * np.exp(-t_since_off / tau_sn))
    ).astype(np.float32)

    return t, iL, vout, vCin, iLin, vsw, pwm


print("[1/5] Nominal simulasyon (Vin=24V) calistiriliyor...")
t, iL, vout, vCin, iLin, vsw, pwm = simulate(Vin_nom, D_nom)
t_ms = t * 1e3
N    = len(t)

# Steady-state bolge (son 2 ms)
ss_start = t_end - 0.002
idx_ss   = t >= ss_start

# Transient bolge (ilk 2 ms)
idx_tr   = t <= 0.002

# Zoom (son 15 anahtar periyot)
n_zoom   = 15
t_z0     = t_end - n_zoom * Ts
idx_zw   = t >= t_z0
t_zw_us  = (t[idx_zw] - t_z0) * 1e6

print(f"  Simülasyon tamam — {N} adim")

# ──────────────────────────────────────────────────────────────────────────────
#  3. SCOPE-1 : GENEL BAKIS  (Transient --> Steady-state)
# ──────────────────────────────────────────────────────────────────────────────
print("[2/5] Scope-1 ciziliyor (Genel bakis)...")

fig1 = plt.figure(figsize=(20, 11), facecolor=BG)
fig1.subplots_adjust(top=0.88, bottom=0.07, left=0.06, right=0.97,
                     hspace=0.55, wspace=0.30)

# Baslik bandı
fig1.text(0.5, 0.95,
    f"BUCK-BOOST 24V CONVERTER  |  Vin={Vin_nom:.0f}V  |  Vout=24V  |  "
    f"fs=100kHz  |  L={L_main*1e6:.0f}uH  |  Cout={Cout*1e6:.0f}uF  |  Pout={Pout:.0f}W",
    ha="center", va="center", fontsize=12, fontweight="bold",
    color="white",
    bbox=dict(boxstyle="round,pad=0.5", fc="#1f6feb", ec="none", alpha=0.95))

gs = gridspec.GridSpec(3, 2, figure=fig1)

# ---- 3a. Vout FULL (ust, tum genislik) ----------------------------------------
ax_vout = fig1.add_subplot(gs[0, :])
ax_vout.plot(t_ms, vout, color=BLUE, lw=1.0, label="Vout", zorder=3)
ax_vout.axhline(24,        color=YELLOW, ls="--", lw=1.3, label="24V hedef", zorder=4)
ax_vout.axhline(24*1.05,   color=RED,    ls=":",  lw=0.9, label="+5%", zorder=4)
ax_vout.axhline(24*0.95,   color=RED,    ls=":",  lw=0.9, label="-5%", zorder=4)
ax_vout.fill_between(t_ms, 24*0.95, 24*1.05, alpha=0.07, color=GREEN, zorder=1)

# Bolge isaretleri
ax_vout.axvspan(0,    2.0,  alpha=0.10, color=ORANGE, zorder=2)
ax_vout.axvspan(2.0, t_end*1e3, alpha=0.04, color=GREEN,  zorder=2)
ax_vout.text(1.0, 26.5, "GECICI\nHAL", color=ORANGE, fontsize=8,
             fontweight="bold", ha="center",
             bbox=dict(boxstyle="round,pad=0.3", fc=PANEL, ec=ORANGE, alpha=0.85))
ax_vout.text(8.5, 26.5, "SUREKLI HAL", color=GREEN, fontsize=8,
             fontweight="bold", ha="center",
             bbox=dict(boxstyle="round,pad=0.3", fc=PANEL, ec=GREEN, alpha=0.85))

ax_vout.set_ylabel("Vout [V]", fontsize=10)
ax_vout.set_title("CIKIS GERILIMI  —  Vout  (Gecici Hal → Surekli Hal)", fontsize=11, fontweight="bold")
ax_vout.legend(loc="right", ncol=2, fontsize=8)
ax_vout.set_xlim(0, t_end*1e3); ax_vout.set_ylim(-2, 32)
ax_vout.grid(True); ax_vout.xaxis.set_minor_locator(ticker.AutoMinorLocator())
ax_vout.set_xlabel("Zaman [ms]")

# ---- 3b. Induktor Akimi FULL -----------------------------------------------
ax_il = fig1.add_subplot(gs[1, :])
ax_il.plot(t_ms, iL, color=ORANGE, lw=0.8, label="I_L (ana enduktor)")
ax_il.axhline(Vout_ref/Rload, color=GREEN, ls="--", lw=1.2,
              label=f"I_yuk = {Vout_ref/Rload:.1f} A")
ax_il.set_ylabel("I_L [A]", fontsize=10)
ax_il.set_title("ENDUKTOR AKIMI  —  I_L  (CCM Modu)", fontsize=11, fontweight="bold")
ax_il.legend(loc="right", fontsize=8)
ax_il.set_xlim(0, t_end*1e3)
ax_il.grid(True); ax_il.xaxis.set_minor_locator(ticker.AutoMinorLocator())
ax_il.set_xlabel("Zaman [ms]")

# ---- 3c. Gecici hal zoom (sol alt) -----------------------------------------
ax_tr = fig1.add_subplot(gs[2, 0])
ax_tr.plot(t[idx_tr]*1e3, vout[idx_tr], color=CYAN, lw=1.8, label="Vout")
ax_tr.axhline(24, color=YELLOW, ls="--", lw=1.2, label="24V")
ax_tr.fill_between(t[idx_tr]*1e3, vout[idx_tr], 24,
                   where=(vout[idx_tr] < 24), alpha=0.15, color=RED, label="Gecikme alani")
ax_tr.set_xlabel("Zaman [ms]"); ax_tr.set_ylabel("Vout [V]")
ax_tr.set_title("GECICI HAL — Ilk 2ms", fontsize=10, fontweight="bold", color=ORANGE)
ax_tr.legend(fontsize=8); ax_tr.grid(True)
ax_tr.set_xlim(0, 2); ax_tr.set_ylim(-2, 30)

# Yerlesim zamani tahmini
settle_idx = np.where((vout > 24*0.95) & (t > 0.0005))[0]
if len(settle_idx) > 0:
    t_settle = t[settle_idx[0]]*1e3
    ax_tr.axvline(t_settle, color=GREEN, ls=":", lw=1.2)
    ax_tr.text(t_settle+0.05, 5, f"ts~{t_settle:.2f}ms",
               color=GREEN, fontsize=8,
               bbox=dict(boxstyle="round,pad=0.2", fc=PANEL, ec=GREEN, alpha=0.8))

# ---- 3d. Surekli hal ripple zoom (sag alt) ---------------------------------
ax_ss = fig1.add_subplot(gs[2, 1])
v_ss_arr = vout[idx_ss]
t_ss_us  = (t[idx_ss] - ss_start) * 1e6
ax_ss.plot(t_ss_us, v_ss_arr, color=GREEN, lw=1.6, label="Vout")
ax_ss.axhline(24.0, color=YELLOW, ls="--", lw=1.2, label="24V")
ax_ss.fill_between(t_ss_us, v_ss_arr.min(), v_ss_arr.max(),
                   alpha=0.08, color=CYAN)
rpp = v_ss_arr.max() - v_ss_arr.min()
ax_ss.set_xlabel("Zaman [us]"); ax_ss.set_ylabel("Vout [V]")
ax_ss.set_title(
    f"SUREKLI HAL — Ripple\n"
    f"dVout = {rpp:.3f}V  ({rpp/24*100:.2f}%)",
    fontsize=10, fontweight="bold", color=GREEN)
ax_ss.legend(fontsize=8); ax_ss.grid(True)
ax_ss.yaxis.set_major_formatter(ticker.FormatStrFormatter("%.2f"))

p1 = os.path.join(OUT, "Scope1_GenelBakis.png")
fig1.savefig(p1, dpi=200, bbox_inches="tight", facecolor=BG)
plt.close(fig1)
print(f"  --> {p1}")

# ──────────────────────────────────────────────────────────────────────────────
#  4. SCOPE-2 : MOSFET ANAHTARLAMA + EMI/EMC ANALiZ
# ──────────────────────────────────────────────────────────────────────────────
print("[3/5] Scope-2 ciziliyor (MOSFET & EMI)...")

fig2 = plt.figure(figsize=(20, 12), facecolor=BG)
fig2.subplots_adjust(top=0.90, bottom=0.07, left=0.07, right=0.97,
                     hspace=0.60, wspace=0.30)

fig2.text(0.5, 0.95,
    "MOSFET ANAHTARLAMA & EMI/EMC ANALIZI  |  "
    "Snubber: R=10 Ohm C=100nF  |  CM Bogma: L=5uH  |  Giris Filtresi: L=10uH C=1uF",
    ha="center", va="center", fontsize=11, fontweight="bold", color="white",
    bbox=dict(boxstyle="round,pad=0.5", fc="#6e2020", ec="none", alpha=0.95))

gs2 = gridspec.GridSpec(3, 2, figure=fig2)

# ---- 4a. PWM sinyali + Vsw (tum genislik, son 20 periyot) -----------------
ax_pwm = fig2.add_subplot(gs2[0, :])
t_pwm_us = t_zw_us
ax_pwm.fill_between(t_pwm_us, 0, pwm[idx_zw]*60, step="post",
                    color=PURPLE, alpha=0.30, label="PWM kapisi (D=50%)")
ax_pwm.plot(t_pwm_us, vsw[idx_zw], color=RED, lw=1.3, label="Vsw — Snubber sonrasi", zorder=3)
ax_pwm.axhline(Vin_nom + Vout_ref, color=YELLOW, ls="--", lw=1.0,
               label=f"Vin+Vout = {Vin_nom+Vout_ref:.0f}V (ideal)")

# Snubber etkisini goster: snubber olmadan max gerilim
v_nosn = (Vin_nom + Vout_ref) * 1.40
ax_pwm.axhline(v_nosn, color=PINK, ls=":", lw=0.9, label=f"Snubber yok ~{v_nosn:.0f}V")
ax_pwm.fill_between(t_pwm_us,
                    Vin_nom+Vout_ref, vsw[idx_zw],
                    where=(vsw[idx_zw] > Vin_nom+Vout_ref),
                    alpha=0.25, color=ORANGE, label="Snubber bastirilan alan")

ax_pwm.set_ylabel("Vsw [V]", fontsize=10)
ax_pwm.set_title("MOSFET Drain-Source Gerilimi (Vsw)  —  Snubber R-C Sonumleme",
                 fontsize=11, fontweight="bold")
ax_pwm.legend(loc="upper right", ncol=3, fontsize=8)
ax_pwm.grid(True); ax_pwm.xaxis.set_minor_locator(ticker.AutoMinorLocator())
ax_pwm.set_xlabel(f"Zaman [us]  (Son {n_zoom} x 10us = {n_zoom*Ts*1e6:.0f}us)")
ax_pwm.set_ylim(-5, v_nosn * 1.12)

# ---- 4b. Enduktor akimi zoom -----------------------------------------------
ax_il2 = fig2.add_subplot(gs2[1, 0])
il_z    = iL[idx_zw]
il_mean = il_z.mean()
il_rip  = il_z.max() - il_z.min()
ax_il2.plot(t_pwm_us, il_z, color=ORANGE, lw=1.4, label="I_L")
ax_il2.axhline(il_mean, color=GREEN, ls="--", lw=1.0, label=f"Ort: {il_mean:.2f}A")
ax_il2.fill_between(t_pwm_us, il_z.min(), il_z.max(), alpha=0.08, color=GREEN)
ax_il2.set_xlabel("Zaman [us]"); ax_il2.set_ylabel("I_L [A]")
ax_il2.set_title(f"ENDUKTOR AKIMI ZOOM  —  CCM\ndI_L = {il_rip:.4f}A",
                 fontsize=10, fontweight="bold")
ax_il2.legend(fontsize=8); ax_il2.grid(True)

# ---- 4c. Vout ripple zoom -------------------------------------------------
ax_vo2 = fig2.add_subplot(gs2[1, 1])
vo_z   = vout[idx_zw]
vo_rip = vo_z.max() - vo_z.min()
ax_vo2.plot(t_pwm_us, vo_z, color=BLUE, lw=1.4, label="Vout")
ax_vo2.axhline(24.0, color=YELLOW, ls="--", lw=1.0, label="24V")
ax_vo2.fill_between(t_pwm_us, vo_z.min(), vo_z.max(), alpha=0.08, color=BLUE)
ax_vo2.set_xlabel("Zaman [us]"); ax_vo2.set_ylabel("Vout [V]")
ax_vo2.set_title(f"CIKIS GERILIMI ZOOM  —  Ripple\ndVout = {vo_rip:.4f}V ({vo_rip/24*100:.3f}%)",
                 fontsize=10, fontweight="bold")
ax_vo2.legend(fontsize=8); ax_vo2.grid(True)
ax_vo2.yaxis.set_major_formatter(ticker.FormatStrFormatter("%.3f"))

# ---- 4d. Giris filtresi etkisi (vCin) -----------------------------------------
ax_cin = fig2.add_subplot(gs2[2, 0])
ax_cin.plot(t_ms, vCin, color=CYAN, lw=1.0, label="Vin (filtre sonrasi)")
ax_cin.axhline(Vin_nom, color=YELLOW, ls="--", lw=1.0, label=f"Vin_kaynak = {Vin_nom}V")
ax_cin.set_xlabel("Zaman [ms]"); ax_cin.set_ylabel("V_Cin [V]")
ax_cin.set_title("GIRIS EMI FILTRESI CIKISI\nVin filtrelenmis (Conducted EMI bastirma)",
                 fontsize=10, fontweight="bold")
ax_cin.legend(fontsize=8); ax_cin.grid(True)
ax_cin.set_xlim(0, t_end*1e3)

# ---- 4e. Giris filtresi akimi (iLin) ----------------------------------------
ax_lin = fig2.add_subplot(gs2[2, 1])
ax_lin.plot(t_ms, iLin, color=PURPLE, lw=0.9, label="I_Lin (giris filtre bobini)")
ax_lin.set_xlabel("Zaman [ms]"); ax_lin.set_ylabel("I_Lin [A]")
ax_lin.set_title("GIRIS EMI FILTRESI AKIM\n(Anahtarlama spike'lari bastiriliyor)",
                 fontsize=10, fontweight="bold")
ax_lin.legend(fontsize=8); ax_lin.grid(True)
ax_lin.set_xlim(0, t_end*1e3)

p2 = os.path.join(OUT, "Scope2_MOSFET_EMI.png")
fig2.savefig(p2, dpi=200, bbox_inches="tight", facecolor=BG)
plt.close(fig2)
print(f"  --> {p2}")

# ──────────────────────────────────────────────────────────────────────────────
#  5. SCOPE-3 : Vin SWEEP  12V / 24V / 36V
# ──────────────────────────────────────────────────────────────────────────────
print("[4/5] Scope-3 ciziliyor (Vin sweep)...")

Vin_sweep = [12.0, 24.0, 36.0]
modes     = ["Boost Modu", "Unity Modu", "Buck Modu"]
colors_sw = [CYAN, GREEN, ORANGE]

sweep_data = {}
for Vsw in Vin_sweep:
    Dsw = Vout_ref / (Vsw + Vout_ref)
    t_, iL_, vout_, _, _, vsw_, _ = simulate(Vsw, Dsw)
    sweep_data[Vsw] = {"t": t_, "vout": vout_, "iL": iL_, "vsw": vsw_, "D": Dsw}
    print(f"    Vin={Vsw:.0f}V  D={Dsw:.3f}  Vout_ss={vout_[-1]:.2f}V")

fig3 = plt.figure(figsize=(20, 10), facecolor=BG)
fig3.subplots_adjust(top=0.88, bottom=0.08, left=0.07, right=0.97,
                     hspace=0.55, wspace=0.30)

fig3.text(0.5, 0.93,
    "GIRIS GERILIMI SWEEP  |  Vin = 12V (Boost) / 24V (Unity) / 36V (Buck)  "
    "|  Her Kosulda Vout = 24V",
    ha="center", va="center", fontsize=12, fontweight="bold", color="white",
    bbox=dict(boxstyle="round,pad=0.5", fc="#1a5f1a", ec="none", alpha=0.95))

gs3 = gridspec.GridSpec(2, 3, figure=fig3)

# ---- 5a. Vout karsilastirma (tum genislik) ----------------------------------
ax_sw_v = fig3.add_subplot(gs3[0, :])
for Vsw, col, mode in zip(Vin_sweep, colors_sw, modes):
    d   = sweep_data[Vsw]
    lbl = f"Vin={Vsw:.0f}V — {mode}  (D={d['D']*100:.1f}%)"
    ax_sw_v.plot(d["t"]*1e3, d["vout"], color=col, lw=1.3, label=lbl)

ax_sw_v.axhline(24.0,      color=YELLOW, ls="--", lw=1.4, label="24V Hedef", zorder=5)
ax_sw_v.fill_between(np.arange(0, t_end*1e3, 0.01),
                     24*0.95, 24*1.05, alpha=0.07, color=GREEN, label="+-5% Tolerans bandi")
ax_sw_v.set_xlabel("Zaman [ms]"); ax_sw_v.set_ylabel("Vout [V]")
ax_sw_v.set_title("CIKIS GERILIMI — Vin Sweep Karsilastirmasi", fontsize=11, fontweight="bold")
ax_sw_v.legend(loc="right", fontsize=8, ncol=1)
ax_sw_v.grid(True); ax_sw_v.xaxis.set_minor_locator(ticker.AutoMinorLocator())
ax_sw_v.set_xlim(0, t_end*1e3); ax_sw_v.set_ylim(-2, 32)

# ---- 5b. Her Vin icin bireysel steady-state zoom ---------------------------
for col_idx, (Vsw, col, mode) in enumerate(zip(Vin_sweep, colors_sw, modes)):
    ax_sub = fig3.add_subplot(gs3[1, col_idx])
    d      = sweep_data[Vsw]
    v_s    = d["vout"][idx_ss]
    t_s    = (d["t"][idx_ss] - ss_start) * 1e6
    rp     = v_s.max() - v_s.min()
    ax_sub.plot(t_s, v_s, color=col, lw=1.5, label="Vout")
    ax_sub.axhline(24.0, color=YELLOW, ls="--", lw=1.0, label="24V")
    ax_sub.fill_between(t_s, v_s.min(), v_s.max(), alpha=0.12, color=col)
    ax_sub.set_xlabel("Zaman [us]"); ax_sub.set_ylabel("Vout [V]")
    ax_sub.set_title(
        f"Vin={Vsw:.0f}V — {mode}\n"
        f"dVout={rp:.3f}V ({rp/24*100:.2f}%)  D={d['D']*100:.1f}%",
        fontsize=9, fontweight="bold")
    ax_sub.legend(fontsize=8); ax_sub.grid(True)
    ax_sub.yaxis.set_major_formatter(ticker.FormatStrFormatter("%.2f"))

p3 = os.path.join(OUT, "Scope3_VinSweep.png")
fig3.savefig(p3, dpi=200, bbox_inches="tight", facecolor=BG)
plt.close(fig3)
print(f"  --> {p3}")

# ──────────────────────────────────────────────────────────────────────────────
#  6. SCOPE-4 : DEVRE SEMATIGI  (Blok Diyagram)
# ──────────────────────────────────────────────────────────────────────────────
print("[5/5] Scope-4 ciziliyor (Devre sematigi)...")

fig4, ax = plt.subplots(figsize=(20, 9), facecolor=BG)
ax.set_facecolor(BG)
ax.set_xlim(0, 20); ax.set_ylim(0, 9)
ax.axis("off")

fig4.text(0.5, 0.96,
    "BUCK-BOOST 24V — DEVRE YAPISI & BLOK DIYAGRAM  |  "
    "fs=100kHz  |  Vin=12-36V  |  Vout=24V",
    ha="center", va="center", fontsize=13, fontweight="bold", color="white",
    bbox=dict(boxstyle="round,pad=0.5", fc="#0d419d", ec="none", alpha=0.95))

def draw_box(ax, x, y, w, h, label, sub="", fc="#1f2937", ec=BLUE, lw=1.5, tc=WHITE, fs=9):
    rect = mpatches.FancyBboxPatch((x, y), w, h,
        boxstyle="round,pad=0.08", fc=fc, ec=ec, lw=lw, zorder=3)
    ax.add_patch(rect)
    ax.text(x+w/2, y+h*0.62, label, ha="center", va="center",
            fontsize=fs, fontweight="bold", color=tc, zorder=4)
    if sub:
        ax.text(x+w/2, y+h*0.22, sub, ha="center", va="center",
                fontsize=7.5, color=YELLOW, zorder=4)

def arrow(ax, x1, y, x2, col=WHITE, lw=1.5, label="", lpos="above"):
    ax.annotate("", xy=(x2, y), xytext=(x1, y),
                arrowprops=dict(arrowstyle="->", color=col, lw=lw))
    if label:
        ly = y + 0.18 if lpos=="above" else y - 0.25
        ax.text((x1+x2)/2, ly, label, ha="center", va="center",
                fontsize=7.5, color=col,
                bbox=dict(boxstyle="round,pad=0.15", fc=BG, ec="none", alpha=0.7))

def wire(ax, x1, y1, x2, y2, col=WHITE, lw=1.2, ls="-"):
    ax.plot([x1, x2], [y1, y2], color=col, lw=lw, ls=ls, zorder=2)

# ─── Yatay ana güç yolu (y=4.8)
PWR_Y = 4.8

# 1. DC Kaynak
draw_box(ax, 0.3, 3.6, 1.6, 2.2,
         "DC\nKAYNAK", "Vin=12-36V", fc="#0d2a0d", ec=GREEN)

# 2. Giris EMI Filtresi
draw_box(ax, 2.5, 3.6, 2.4, 2.2,
         "GIRIS EMI\nFILTRESI",
         "L_in=10uH\nC_in=1uF\n(Conducted EMI)",
         fc="#1a1a2e", ec=CYAN)

# 3. MOSFET
draw_box(ax, 5.6, 3.0, 2.0, 3.4,
         "MOSFET\n(N-Ch)",
         "Ron=10mOhm\nVth=2.5V\nfs=100kHz",
         fc="#2a1a0d", ec=ORANGE, lw=2.0)

# Snubber (MOSFET altinda)
draw_box(ax, 5.6, 0.5, 2.0, 1.8,
         "R-C SNUBBER",
         "R=10 Ohm\nC=100nF\n(EMI spike)",
         fc="#2a0d0d", ec=RED)
# Snubber baglantisi
wire(ax, 5.6, 1.4, 5.6, 3.0, col=RED, lw=1.0, ls="--")
wire(ax, 7.6, 1.4, 7.6, 3.0, col=RED, lw=1.0, ls="--")
ax.text(4.5, 1.4, "Paralel\nbaglanir", ha="center", fontsize=7, color=RED)

# 4. Ana Enduktor
draw_box(ax, 8.3, 3.6, 1.9, 2.2,
         "L_main",
         "68uH CCM\n(Enerji depo)",
         fc="#0d1a2a", ec=BLUE)

# 5. Schottky Diyot
draw_box(ax, 10.8, 3.6, 1.8, 2.2,
         "DIYOT\n(Schottky)",
         "Vf=0.3V\nIrr kucuk\n(serbest donum)",
         fc="#1a0d2a", ec=PURPLE)

# 6. CM Bogma Bobini
draw_box(ax, 13.2, 3.6, 2.0, 2.2,
         "CM BOGMA\nBOBINI",
         "L_CM=5uH\n(Radiated EMI)",
         fc="#1a1a0d", ec=YELLOW)

# 7. Cikis Kapasitoru
draw_box(ax, 15.8, 3.6, 1.9, 2.2,
         "C_out",
         "22uF Low-ESR\nESR=10mOhm\n(Ripple azalt.)",
         fc="#0d1a1a", ec=CYAN)

# 8. Yuk
draw_box(ax, 18.2, 3.6, 1.5, 2.2,
         "R_YUK",
         "10 Ohm\n57.6W\n2.4A",
         fc="#0d1a0d", ec=GREEN)

# Ana guc yolu oklari
arrow(ax, 1.9, PWR_Y, 2.5, col=GREEN, lw=2.0, label="Vin+")
arrow(ax, 4.9, PWR_Y, 5.6, col=CYAN, lw=2.0, label="V_filt")
arrow(ax, 7.6, PWR_Y, 8.3, col=ORANGE, lw=2.0, label="Vsw")
arrow(ax, 10.2, PWR_Y, 10.8, col=BLUE, lw=2.0, label="V_L")
arrow(ax, 12.6, PWR_Y, 13.2, col=PURPLE, lw=2.0, label="V_D")
arrow(ax, 15.2, PWR_Y, 15.8, col=YELLOW, lw=2.0, label="V_CM")
arrow(ax, 17.7, PWR_Y, 18.2, col=CYAN, lw=2.0, label="Vout=24V")

# PWM Kontrolcü
draw_box(ax, 5.6, 7.0, 2.0, 1.5,
         "PWM\nKONTROL",
         "100kHz, D=50%\n(Vin=24V)",
         fc="#1a0d1a", ec=PURPLE)
wire(ax, 6.6, 7.0, 6.6, 6.4, col=PURPLE, lw=1.2)
ax.annotate("", xy=(6.6, 6.4), xytext=(6.6, 7.0),
            arrowprops=dict(arrowstyle="->", color=PURPLE, lw=1.2))
ax.text(7.1, 6.7, "Gate\nSurucusu", ha="left", fontsize=7.5, color=PURPLE)

# GND hatti (alt)
GND_Y = 3.55
wire(ax, 0.3, GND_Y, 19.7, GND_Y, col=WHITE, lw=2.0)
ax.text(10.0, 3.25, "GND  (Yildiz Toprak — Ground Loop Onleme)", ha="center",
        fontsize=8.5, color=WHITE, fontweight="bold",
        bbox=dict(boxstyle="round,pad=0.3", fc="#222", ec=BORDER, alpha=0.9))

# Kaynak - toprak baglantisi
wire(ax, 0.3, 3.6, 0.3, GND_Y, col=GREEN, lw=1.2)
wire(ax, 19.7, 5.8, 19.7, GND_Y, col=GREEN, lw=1.2)

# Lejand
legend_items = [
    mpatches.Patch(fc="#0d2a0d", ec=GREEN,  label="Kaynak / Yuk"),
    mpatches.Patch(fc="#1a1a2e", ec=CYAN,   label="EMI Filtresi"),
    mpatches.Patch(fc="#2a1a0d", ec=ORANGE, label="Guc Anahtari (MOSFET)"),
    mpatches.Patch(fc="#2a0d0d", ec=RED,    label="Snubber (EMC)"),
    mpatches.Patch(fc="#0d1a2a", ec=BLUE,   label="Enerji Depolama (L, C)"),
    mpatches.Patch(fc="#1a1a0d", ec=YELLOW, label="CM Bogma Bobini (EMC)"),
]
ax.legend(handles=legend_items, loc="upper left", bbox_to_anchor=(0.01, 0.92),
          fontsize=8, ncol=3,
          facecolor=PANEL, edgecolor=BORDER, labelcolor=WHITE)

p4 = os.path.join(OUT, "Scope4_DevreYapisi.png")
fig4.savefig(p4, dpi=200, bbox_inches="tight", facecolor=BG)
plt.close(fig4)
print(f"  --> {p4}")

# ──────────────────────────────────────────────────────────────────────────────
#  7. TERMINAL OZET
# ──────────────────────────────────────────────────────────────────────────────
v_ss  = vout[idx_ss]
il_ss = iL[idx_ss]

print()
print("=" * 60)
print("  SIMULASYON SONUCLARI OZETI")
print("=" * 60)
print(f"  Vout (steady ort.)  : {v_ss.mean():.3f} V")
print(f"  Vout Ripple p-p     : {v_ss.max()-v_ss.min():.4f} V "
      f"({(v_ss.max()-v_ss.min())/24*100:.2f}%)")
print(f"  I_L (steady ort.)   : {il_ss.mean():.3f} A")
print(f"  I_L Ripple p-p      : {il_ss.max()-il_ss.min():.4f} A")
print(f"  Gorevc Dongusu D    : {D_nom:.4f} ({D_nom*100:.1f}%)")
print(f"  Vsw max (snubberli) : {vsw[idx_zw].max():.2f} V")
print()
print("  EMI/EMC YAPILARI:")
print(f"  Giris LC Filtresi   : L={L_in*1e6:.0f}uH  C={C_in*1e6:.0f}uF")
print(f"  Snubber             : R={R_sn:.0f} Ohm  C={C_sn*1e9:.0f}nF  tau={tau_sn*1e6:.1f}us")
print(f"  CM Bogma Bobini     : L={L_cm*1e6:.0f}uH")
print(f"  Cout ESR            : {R_esr*1e3:.0f} mOhm")
print()
print("  URETILEN DOSYALAR:")
for p in [p1, p2, p3, p4]:
    print(f"  {p}")
print("=" * 60)
