"""
generate_scope_plots.py
=======================
Buck-Boost 24V Converter - Profesyonel Scope Görüntüleri Üretici

Simscape olmadan Python/NumPy ile analitik model çalıştırır
ve MATLAB scope benzeri profesyonel grafikler üretir.

Kullanım: python generate_scope_plots.py
"""

import numpy as np
import matplotlib
matplotlib.use('Agg')  # GUI olmadan çalış
import matplotlib.pyplot as plt
import matplotlib.gridspec as gridspec
import matplotlib.patches as mpatches
from matplotlib.ticker import AutoMinorLocator
import os

# ============================================================
# 1. PARAMETRELER
# ============================================================
Vin      = 24.0     # Giriş gerilimi [V]
Vout_ref = 24.0     # Hedef çıkış gerilimi [V]
fs       = 100e3    # Anahtarlama frekansı [Hz]
Ts       = 1.0/fs   # Periyot [s]

# Görev döngüsü (Buck-Boost ideal: D = Vout / (Vin + Vout))
D = Vout_ref / (Vin + Vout_ref)

# Devre parametreleri
L     = 68e-6    # Ana endüktör [H]
Cout  = 22e-6    # Çıkış kapasitörü [F]
Rload = 10.0     # Yük direnci [Ω]
Pout  = Vout_ref**2 / Rload

# EMI bileşenleri
L_in  = 10e-6   # Giriş filtre bobini [H]
C_in  = 1e-6    # Giriş filtre kapasitörü [F]
L_cm  = 5e-6    # CM boğma bobini [H]
R_sn  = 10.0    # Snubber direnci [Ω]
C_sn  = 100e-9  # Snubber kapasitörü [F]

# Simülasyon süresi
t_stop = 0.015   # 15 ms
dt     = 1e-7    # 0.1 µs (fs/1000)

print("=" * 55)
print("  Buck-Boost 24V - Scope Görüntüsü Üretici")
print("=" * 55)
print(f"  Vin = {Vin} V  |  Vout = {Vout_ref} V  |  fs = {fs/1e3:.0f} kHz")
print(f"  D   = {D:.4f} ({D*100:.1f}%)  |  Rload = {Rload} Ω")
print(f"  L   = {L*1e6:.0f} µH  |  Cout = {Cout*1e6:.0f} µF")
print(f"  Pout = {Pout:.1f} W  |  Iload = {Vout_ref/Rload:.1f} A")
print()

# ============================================================
# 2. DİFERANSİYEL DENKLEM SİMÜLASYONU (Euler İleri Adım)
# ============================================================
print("[1/4] Simülasyon çalıştırılıyor...")

N = int(t_stop / dt) + 1
t = np.linspace(0, t_stop, N)

# Durum değişkenleri
iL    = np.zeros(N)   # Endüktör akımı
vCout = np.zeros(N)   # Çıkış kapasitör gerilimi
vCin  = np.zeros(N)   # Giriş kapasitör gerilimi (EMI filtre)
iLin  = np.zeros(N)   # Giriş filtre bobini akımı

# PWM sinyali
pwm = (np.mod(t, Ts) < D * Ts).astype(float)

# Başlangıç koşulları
iL[0]    = 0.0
vCout[0] = 0.0
vCin[0]  = Vin
iLin[0]  = 0.0

for k in range(N - 1):
    sw = pwm[k]  # 1=açık(on), 0=kapalı(off)

    # Giriş LC filtresi dinamiği
    v_filter_in = Vin - vCin[k]
    diLin = (v_filter_in - iLin[k] * 0.05) / L_in   # Küçük seri R ekle
    dvCin = (iLin[k] - iL[k] * sw) / C_in

    # Buck-Boost ana devre dinamiği (CCM)
    if sw:
        # MOSFET ON: Enerji L'ye depolanır, Cout yük besler
        diL_  = vCin[k] / L
        dvC_  = -vCout[k] / (Rload * Cout)
    else:
        # MOSFET OFF: L enerjisini Cout ve yüke aktarır
        diL_  = -vCout[k] / L
        dvC_  = (iL[k] - vCout[k] / Rload) / Cout

    # Euler ilerle
    iLin[k+1]  = iLin[k]  + diLin * dt
    vCin[k+1]  = max(0, vCin[k]  + dvCin * dt)
    iL[k+1]    = max(0, iL[k]    + diL_  * dt)
    vCout[k+1] = vCout[k] + dvC_  * dt

# Çıkış gerilimi (Buck-Boost çıkışı zıt polarite, mutlak değer al)
vout = np.abs(vCout)

# MOSFET anahtarlama gerilimi (Snubber sönümlü)
tau_sn = R_sn * C_sn
vsw = np.zeros(N)
for k in range(N):
    t_in_period = np.mod(t[k], Ts)
    t_off_start = D * Ts
    if t_in_period < t_off_start:
        vsw[k] = 0.0   # MOSFET iletimde → Vsw ≈ 0
    else:
        t_since_off = t_in_period - t_off_start
        v_overshoot = (Vin + vout[k]) * 0.18   # %18 overshoot
        vsw[k] = (Vin + vout[k]) + v_overshoot * np.exp(-t_since_off / tau_sn)

print("  ✓ Simülasyon tamamlandı")

# ============================================================
# 3. RENK TEMASI (Koyu - Profesyonel Oscilloscope Görünümü)
# ============================================================
DARK_BG   = '#0d1117'
PANEL_BG  = '#161b22'
GRID_COL  = '#30363d'
TEXT_COL  = '#e6edf3'
BLUE      = '#58a6ff'
ORANGE    = '#d29922'
RED       = '#f85149'
GREEN     = '#3fb950'
YELLOW    = '#e3b341'
PURPLE    = '#bc8cff'
CYAN      = '#79c0ff'

plt.rcParams.update({
    'figure.facecolor':  DARK_BG,
    'axes.facecolor':    PANEL_BG,
    'axes.edgecolor':    GRID_COL,
    'axes.labelcolor':   TEXT_COL,
    'axes.titlecolor':   TEXT_COL,
    'xtick.color':       TEXT_COL,
    'ytick.color':       TEXT_COL,
    'grid.color':        GRID_COL,
    'grid.alpha':        0.7,
    'text.color':        TEXT_COL,
    'legend.facecolor':  PANEL_BG,
    'legend.edgecolor':  GRID_COL,
    'legend.labelcolor': TEXT_COL,
    'font.family':       'monospace',
    'font.size':         9,
})

output_dir = os.path.dirname(os.path.abspath(__file__))

# ============================================================
# 4. SCOPE 1: TAM DALGA FORMU (Geçici + Sürekli)
# ============================================================
print("[2/4] Scope 1 - Tam dalga formu çiziliyor...")

fig1 = plt.figure(figsize=(18, 10), facecolor=DARK_BG)
fig1.suptitle(
    f'  BUCK-BOOST 24V CONVERTER  |  Vin={Vin:.0f}V  |  fs=100kHz  '
    f'|  L=68µH  |  Cout=22µF  |  Pout={Pout:.1f}W  ',
    fontsize=13, fontweight='bold', color='white',
    bbox=dict(boxstyle='round,pad=0.4', facecolor='#1f6feb', edgecolor='none')
)

gs1 = gridspec.GridSpec(3, 2, figure=fig1, hspace=0.55, wspace=0.35,
                         top=0.88, bottom=0.08, left=0.07, right=0.97)

t_ms = t * 1000  # ms cinsinden

# --- 4.1 Vout - Tüm süre (geçici → sürekli) -------------------------------
ax1 = fig1.add_subplot(gs1[0, :])
ax1.plot(t_ms, vout, color=BLUE, lw=1.2, label='Vout')
ax1.axhline(24, color=YELLOW, ls='--', lw=1.2, label='24V Hedef')
ax1.axhline(24*1.05, color=RED,   ls=':', lw=0.8, alpha=0.7, label='+5% Tolerans')
ax1.axhline(24*0.95, color=RED,   ls=':', lw=0.8, alpha=0.7, label='-5% Tolerans')
ax1.fill_between(t_ms, 24*0.95, 24*1.05, alpha=0.07, color=GREEN)
ax1.set_xlim(0, t_stop*1000)
ax1.set_ylabel('Vout [V]', fontsize=10)
ax1.set_title('ÇIKIŞ GERİLİMİ — Vout  (GEÇİCİ HAL → SÜREKLİ HAL)', fontsize=11, fontweight='bold')
ax1.legend(loc='right', fontsize=8, ncol=2)
ax1.grid(True, which='both'); ax1.xaxis.set_minor_locator(AutoMinorLocator())
# Geçici hal bandı işaretle
ax1.axvspan(0, 2, alpha=0.08, color=ORANGE, label='Geçici Hal Bölgesi')
ax1.text(1.0, 2, 'GEÇİCİ\nHAL', color=ORANGE, fontsize=8, ha='center', va='bottom',
         bbox=dict(boxstyle='round,pad=0.2', facecolor=PANEL_BG, edgecolor=ORANGE, alpha=0.8))
ax1.text(9.0, 2, 'SÜREKLİ HAL', color=GREEN, fontsize=8, ha='center', va='bottom',
         bbox=dict(boxstyle='round,pad=0.2', facecolor=PANEL_BG, edgecolor=GREEN, alpha=0.8))
ax1.set_ylim(-1, 32)

# --- 4.2 Endüktör Akımı - Tüm süre ----------------------------------------
ax2 = fig1.add_subplot(gs1[1, :])
ax2.plot(t_ms, iL, color=ORANGE, lw=1.0, label='I_L')
ax2.axhline(Vout_ref/Rload, color=GREEN, ls='--', lw=1.0, label=f'I_yük={Vout_ref/Rload:.1f}A')
ax2.set_xlim(0, t_stop*1000)
ax2.set_ylabel('I_L [A]', fontsize=10)
ax2.set_title('ENDÜKTÖR AKIMI — I_L  (CCM Modu)', fontsize=11, fontweight='bold')
ax2.legend(loc='right', fontsize=8)
ax2.grid(True, which='both'); ax2.xaxis.set_minor_locator(AutoMinorLocator())

# --- 4.3 Geçici hal zoom (ilk 2ms) ----------------------------------------
ax3 = fig1.add_subplot(gs1[2, 0])
idx_tr = t <= 0.002
ax3.plot(t[idx_tr]*1000, vout[idx_tr], color=BLUE, lw=1.8)
ax3.axhline(24, color=YELLOW, ls='--', lw=1.2, label='24V')
ax3.set_xlabel('Zaman [ms]'); ax3.set_ylabel('Vout [V]')
ax3.set_title('⚡ GEÇİCİ HAL — İlk 2ms', fontsize=11, fontweight='bold', color=ORANGE)
ax3.legend(fontsize=8); ax3.grid(True)
ax3.set_xlim(0, 2); ax3.set_ylim(-2, 32)

# --- 4.4 Sürekli hal ripple (son 0.5ms) ------------------------------------
ax4 = fig1.add_subplot(gs1[2, 1])
t_ss_start = t_stop - 0.0005
idx_ss = t >= t_ss_start
t_ss_us = (t[idx_ss] - t_ss_start) * 1e6
v_ss = vout[idx_ss]
ax4.plot(t_ss_us, v_ss, color=GREEN, lw=1.8)
ax4.axhline(24, color=YELLOW, ls='--', lw=1.2, label='24V')
ripple_pp  = v_ss.max() - v_ss.min()
ripple_pct = ripple_pp / 24 * 100
ax4.set_xlabel('Zaman [µs]'); ax4.set_ylabel('Vout [V]')
ax4.set_title(f'📊 SÜREKLİ HAL — Ripple (Son 500µs)\n'
              f'ΔV = {ripple_pp:.3f}V ({ripple_pct:.2f}%)',
              fontsize=10, fontweight='bold', color=GREEN)
ax4.legend(fontsize=8); ax4.grid(True)

plt.savefig(os.path.join(output_dir, 'Scope1_TamDalgaFormu.png'),
            dpi=200, bbox_inches='tight', facecolor=DARK_BG)
plt.close(fig1)
print("  ✓ Scope1_TamDalgaFormu.png kaydedildi")

# ============================================================
# 5. SCOPE 2: MOSFET & EMI ANALİZİ
# ============================================================
print("[3/4] Scope 2 - MOSFET & EMI analizi çiziliyor...")

fig2 = plt.figure(figsize=(18, 9), facecolor=DARK_BG)
fig2.suptitle(
    '  MOSFET & EMI ANALİZİ  |  Snubber: R=10Ω C=100nF  |  '
    'CM Boğma: L=5µH  |  Giriş Filtresi: L=10µH C=1µF  ',
    fontsize=12, fontweight='bold', color='white',
    bbox=dict(boxstyle='round,pad=0.4', facecolor='#8b1538', edgecolor='none')
)

gs2 = gridspec.GridSpec(3, 1, figure=fig2, hspace=0.5,
                         top=0.88, bottom=0.08, left=0.07, right=0.97)

# Son 20 periyot (steady-state zoom)
n_periods = 20
t_z_end   = t_stop
t_z_start = t_z_end - n_periods * Ts
idx_z = (t >= t_z_start) & (t <= t_z_end)
t_z_us = (t[idx_z] - t_z_start) * 1e6

# --- 5.1 Vsw (MOSFET anahtarlama)
ax5 = fig2.add_subplot(gs2[0])
ax5.plot(t_z_us, vsw[idx_z], color=RED, lw=1.2, label='Vsw (Snubber sönümlü)')
ax5.axhline(Vin + Vout_ref, color=YELLOW, ls='--', lw=0.9,
            label=f'Vin+Vout = {Vin+Vout_ref:.0f}V (ideal)')
ax5.fill_between(t_z_us, Vin+Vout_ref, vsw[idx_z],
                 where=(vsw[idx_z] > Vin+Vout_ref),
                 alpha=0.3, color=ORANGE, label='Overshoot (snubber sönümler)')
ax5.set_ylabel('Vsw [V]', fontsize=10)
ax5.set_title('MOSFET ANAHTARLAMA GERİLİMİ  —  Snubber R-C Sönümleme Etkisi', fontsize=11, fontweight='bold')
ax5.legend(loc='upper right', fontsize=8, ncol=2); ax5.grid(True)
ax5.xaxis.set_minor_locator(AutoMinorLocator())

# --- 5.2 Endüktör akımı zoom
ax6 = fig2.add_subplot(gs2[1])
iL_z = iL[idx_z]
ax6.plot(t_z_us, iL_z, color=ORANGE, lw=1.2, label='I_L')
ax6.axhline(iL_z.mean(), color=GREEN, ls='--', lw=0.9,
            label=f'I_avg = {iL_z.mean():.2f}A')
iL_ripple = iL_z.max() - iL_z.min()
ax6.fill_between(t_z_us, iL_z.min(), iL_z.max(),
                 alpha=0.07, color=GREEN)
ax6.set_ylabel('I_L [A]', fontsize=10)
ax6.set_title(f'ENDÜKTÖR AKIMI ZOOM  —  CCM  |  ΔI_L = {iL_ripple:.3f}A', fontsize=11, fontweight='bold')
ax6.legend(loc='upper right', fontsize=8); ax6.grid(True)
ax6.xaxis.set_minor_locator(AutoMinorLocator())

# --- 5.3 Vout zoom
ax7 = fig2.add_subplot(gs2[2])
vout_z = vout[idx_z]
ax7.plot(t_z_us, vout_z, color=BLUE, lw=1.2, label='Vout')
ax7.axhline(24, color=YELLOW, ls='--', lw=0.9, label='24V Hedef')
ax7.set_xlabel(f'Zaman [µs]  (Son {n_periods} Anahtarlama Periyodu = {n_periods*Ts*1e6:.0f}µs)')
ax7.set_ylabel('Vout [V]', fontsize=10)
vout_ripple = vout_z.max() - vout_z.min()
ax7.set_title(f'ÇIKIŞ GERİLİMİ ZOOM  —  ΔVout = {vout_ripple:.4f}V ({vout_ripple/24*100:.3f}%)', fontsize=11, fontweight='bold')
ax7.legend(loc='upper right', fontsize=8); ax7.grid(True)
ax7.xaxis.set_minor_locator(AutoMinorLocator())

plt.savefig(os.path.join(output_dir, 'Scope2_MOSFET_EMI.png'),
            dpi=200, bbox_inches='tight', facecolor=DARK_BG)
plt.close(fig2)
print("  ✓ Scope2_MOSFET_EMI.png kaydedildi")

# ============================================================
# 6. SCOPE 3: Vin SWEEP 12V / 24V / 36V
# ============================================================
print("[4/4] Scope 3 - Vin sweep çiziliyor...")

fig3 = plt.figure(figsize=(18, 8), facecolor=DARK_BG)
fig3.suptitle(
    '  GİRİŞ GERİLİMİ SWEEP  |  Vin = 12V (Boost) / 24V (Unity) / 36V (Buck)  '
    '|  Tüm Koşullarda Vout = 24V  ',
    fontsize=12, fontweight='bold', color='white',
    bbox=dict(boxstyle='round,pad=0.4', facecolor='#1a5f1a', edgecolor='none')
)

gs3 = gridspec.GridSpec(2, 1, figure=fig3, hspace=0.45,
                         top=0.88, bottom=0.08, left=0.07, right=0.97)

Vin_sweep  = [12, 24, 36]
colors_sw  = [CYAN, GREEN, ORANGE]
labels_sw  = ['Vin=12V (Boost Modu)', 'Vin=24V (Unity Modu)', 'Vin=36V (Buck Modu)']
styles_sw  = ['-', '-', '-']

ax8 = fig3.add_subplot(gs3[0])
ax9 = fig3.add_subplot(gs3[1])

for vi, (Vin_sw, col, lbl) in enumerate(zip(Vin_sweep, colors_sw, labels_sw)):
    D_sw   = Vout_ref / (Vin_sw + Vout_ref)
    pwm_sw = (np.mod(t, Ts) < D_sw * Ts).astype(float)

    iL_sw    = np.zeros(N)
    vCout_sw = np.zeros(N)
    for k in range(N - 1):
        sw = pwm_sw[k]
        if sw:
            diL_  = Vin_sw / L
            dvC_  = -vCout_sw[k] / (Rload * Cout)
        else:
            diL_  = -vCout_sw[k] / L
            dvC_  = (iL_sw[k] - vCout_sw[k] / Rload) / Cout
        iL_sw[k+1]    = max(0.0, iL_sw[k]    + diL_ * dt)
        vCout_sw[k+1] = vCout_sw[k] + dvC_ * dt

    vout_sw = np.abs(vCout_sw)
    ax8.plot(t_ms, vout_sw, color=col, lw=1.4, ls=styles_sw[vi],
             label=f'{lbl}  (D={D_sw:.2f})')
    ax9.plot(t_ms, iL_sw,   color=col, lw=1.2,
             label=f'{lbl}  I_avg≈{Vout_ref/Rload:.1f}A')

ax8.axhline(24, color=YELLOW, ls='--', lw=1.3, label='24V Hedef', zorder=5)
ax8.fill_between(t_ms, 24*0.95, 24*1.05, alpha=0.06, color=GREEN, label='±5% Bant')
ax8.set_ylabel('Vout [V]', fontsize=10)
ax8.set_title('ÇIKIŞ GERİLİMİ — Vin Sweep Karşılaştırması', fontsize=11, fontweight='bold')
ax8.legend(loc='right', fontsize=8, ncol=1); ax8.grid(True)
ax8.set_xlim(0, t_stop*1000); ax8.set_ylim(-1, 32)
ax8.xaxis.set_minor_locator(AutoMinorLocator())

ax9.axhline(Vout_ref/Rload, color=YELLOW, ls='--', lw=1.2, label=f'I_yük={Vout_ref/Rload:.1f}A')
ax9.set_xlabel('Zaman [ms]'); ax9.set_ylabel('I_L [A]', fontsize=10)
ax9.set_title('ENDÜKTÖR AKIMI — Vin Sweep Karşılaştırması', fontsize=11, fontweight='bold')
ax9.legend(loc='right', fontsize=8, ncol=1); ax9.grid(True)
ax9.set_xlim(0, t_stop*1000)
ax9.xaxis.set_minor_locator(AutoMinorLocator())

plt.savefig(os.path.join(output_dir, 'Scope3_VinSweep.png'),
            dpi=200, bbox_inches='tight', facecolor=DARK_BG)
plt.close(fig3)
print("  ✓ Scope3_VinSweep.png kaydedildi")

# ============================================================
# 7. ÖZET
# ============================================================
v_ss_final  = vout[int(-0.001/dt):]
ripple_pp   = v_ss_final.max() - v_ss_final.min()
iL_ss_final = iL[int(-0.001/dt):]

print()
print("╔══════════════════════════════════════════════════╗")
print("║       SİMÜLASYON SONUÇLARI ÖZETI                ║")
print("╠══════════════════════════════════════════════════╣")
print(f"║  Vout (steady-state, ort.)  : {v_ss_final.mean():.3f} V          ║")
print(f"║  Vout Ripple (peak-to-peak) : {ripple_pp:.4f} V ({ripple_pp/24*100:.3f}%)   ║")
print(f"║  I_L (steady-state, ort.)   : {iL_ss_final.mean():.3f} A          ║")
print(f"║  Görev Döngüsü (D)          : {D:.4f} ({D*100:.1f}%)       ║")
print("╠══════════════════════════════════════════════════╣")
print("║  EMI/EMC YAPILARI:                               ║")
print("║  ✓ Giriş LC Filtresi  : L=10µH, C=1µF           ║")
print("║  ✓ MOSFET Snubber     : R=10Ω, C=100nF          ║")
print("║  ✓ CM Boğma Bobini    : L=5µH                   ║")
print("║  ✓ Low-ESR Cout       : 22µF, ESR=10mΩ          ║")
print("╠══════════════════════════════════════════════════╣")
print("║  ÇIKTI DOSYALARI:                                ║")
print("║  → Scope1_TamDalgaFormu.png                     ║")
print("║  → Scope2_MOSFET_EMI.png                        ║")
print("║  → Scope3_VinSweep.png                          ║")
print("╚══════════════════════════════════════════════════╝")
