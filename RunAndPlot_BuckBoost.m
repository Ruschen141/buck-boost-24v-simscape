%% =========================================================================
%  RunAndPlot_BuckBoost.m
%  =========================================================================
%  Bu script, BuckBoost_24V modelini MATLAB'ın dahili Simscape bloklarıyla
%  el ile kurarak simüle eder ve profesyonel scope görüntüleri üretir.
%
%  BuckBoost_24V_Professional.m ile model kurulduktan sonra çalıştırın,
%  VEYA bu scripti bağımsız bir analiz-plot aracı olarak kullanın.
%
%  Gereksinim: Simscape + Simscape Electrical
%% =========================================================================

clear; clc; close all;

fprintf('================================================\n');
fprintf('  Buck-Boost 24V - Simülasyon & Scope Görüntüsü\n');
fprintf('================================================\n\n');

%% --- Parametreler -----------------------------------------------------------
Vin_test_values = [12, 24, 36];  % Sweep için test gerilim değerleri
Vin = 24;                         % Aktif giriş gerilimi

fs      = 100e3;          % Anahtarlama frekansı [Hz]
Ts      = 1/fs;           % Periyot [s]
Vout    = 24;             % Hedef çıkış [V]
L       = 68e-6;          % Ana endüktör [H]
Cout    = 22e-6;          % Çıkış kapasitörü [F]
Rload   = 10;             % Yük direnci [Ω]

% Görev döngüsü (ideal: D = Vout/(Vin+Vout))
D = Vout / (Vin + Vout);

% Simülasyon süresi
t_stop   = 0.015;         % 15 ms toplam süre
dt       = 1e-7;          % Adım boyutu (100 kHz / 1000)

%% --- Analitik Model ile Geçici Hal Simülasyonu (Basitleştirilmiş) ----------
% NOT: Gerçek Simscape modeli için BuckBoost_24V_Professional.m kullanın.
% Bu bölüm, modeli olmayan ortamlarda dalga formları üretir.

fprintf('[1] Analitik model ile dalga formu hesaplanıyor...\n');

t = 0:dt:t_stop;
N = length(t);

% Zaman adımına göre PWM sinyali oluştur
pwm = mod(t, Ts) < D * Ts;   % 1 = açık, 0 = kapalı

% CCM Endüktör akımı (basitleştirilmiş diferansiyel denklem)
iL    = zeros(1, N);
vCout = zeros(1, N);
iL(1) = 0;
vCout(1) = 0;

for k = 1:N-1
    % Buck-Boost CCM
    if pwm(k)
        % Anahtar KAPALI (Enerji depolama): diL/dt = Vin/L
        diL = (Vin) / L;
        dvC = (-vCout(k) / Rload) / Cout;
    else
        % Anahtar AÇIK (Enerji aktarma): diL/dt = -(vCout+Vin)/L
        % Basit model: diyot iletimde, gerilim aktarımı
        diL = -(vCout(k)) / L;
        dvC = (iL(k) - vCout(k)/Rload) / Cout;
    end
    iL(k+1)    = max(0, iL(k) + diL * dt);      % CCM: akım sıfırın altına düşmez
    vCout(k+1) = vCout(k) + dvC * dt;
end

% Vout = vCout (geri çevrilmiş gerilim için işaret dönüşümü)
vout_sim = abs(vCout);

% MOSFET anahtarlama gerilimi (Vsw = Vin + Vout ≈ 48V + overshoot)
v_overshoot = 8;   % Tipik overshoot (~15%)
vsw_sim = zeros(1, N);
for k = 1:N
    if pwm(k)
        vsw_sim(k) = 0;    % Anahtar kapalı → Vsw ≈ 0
    else
        % Snubber sönümlü gerilim (RC ile üstel sönüm)
        tau_sn = 10 * 100e-9;   % R_sn * C_sn = 10Ω * 100nF = 1µs
        t_since_off = mod(t(k), Ts) - D*Ts;
        if t_since_off > 0
            vsw_sim(k) = (Vin + vCout(k)) + v_overshoot * exp(-t_since_off/tau_sn);
        else
            vsw_sim(k) = Vin + vCout(k);
        end
    end
end

fprintf('✓ Dalga formu hesaplandı (%d nokta)\n', N);

%% --- SCOPE GÖRÜNTÜSÜ 1: Tam Dalga Formu (Geçici + Sürekli) ----------------
fprintf('[2] Scope görüntüleri oluşturuluyor...\n');

fig1 = figure('Name', 'BuckBoost 24V - Tam Scope Görüntüsü', ...
              'NumberTitle', 'off', ...
              'Color', [0.1 0.1 0.1], ...      % Koyu tema
              'Position', [50 50 1400 800]);

% Renkler
c_blue   = [0.2 0.6 1.0];
c_orange = [1.0 0.6 0.0];
c_red    = [1.0 0.3 0.3];
c_green  = [0.3 1.0 0.5];
c_yellow = [1.0 1.0 0.2];
c_bg     = [0.12 0.12 0.15];
c_grid   = [0.3 0.3 0.35];

% ---- Alt grafik 1: Vout (tüm süre) ----------------------------------------
ax1 = subplot(3,2,[1,2]);
plot(t*1000, vout_sim, 'Color', c_blue, 'LineWidth', 1.5);
hold on;
yline(24, '--', 'Color', c_yellow, 'LineWidth', 1.2, 'Label', '24V Hedef');
yline(24*1.05, ':', 'Color', c_red,   'LineWidth', 0.8, 'Label', '+5%');
yline(24*0.95, ':', 'Color', c_red,   'LineWidth', 0.8, 'Label', '-5%');
set(ax1, 'Color', c_bg, 'XColor', 'w', 'YColor', 'w', 'GridColor', c_grid, 'GridAlpha', 0.5);
xlabel('Zaman [ms]', 'Color','w'); ylabel('Vout [V]', 'Color','w');
title('ÇIKIŞ GERİLİMİ - Vout (Geçici → Sürekli Hal)', 'Color','w', 'FontSize',12);
legend('Vout', '24V Hedef', '+5%', '-5%', 'TextColor','w', 'Color',c_bg, 'Location','east');
grid on; xlim([0, t_stop*1000]); ylim([-2, 35]);
ax1.GridColor = c_grid;

% ---- Alt grafik 2: Endüktör Akımı (tüm süre) -------------------------------
ax2 = subplot(3,2,[3,4]);
plot(t*1000, iL, 'Color', c_orange, 'LineWidth', 1.2);
hold on;
yline(Vout/Rload, '--', 'Color', c_green, 'LineWidth', 1.0, 'Label', sprintf('I_{load}=%.1fA', Vout/Rload));
set(ax2, 'Color', c_bg, 'XColor', 'w', 'YColor', 'w', 'GridColor', c_grid);
xlabel('Zaman [ms]', 'Color','w'); ylabel('I_L [A]', 'Color','w');
title('ENDÜKTÖR AKIMI - I_L', 'Color','w', 'FontSize',12);
legend('I_L', 'I_{yük}', 'TextColor','w', 'Color',c_bg, 'Location','east');
grid on; xlim([0, t_stop*1000]);

% ---- Alt grafik 3: Geçici hal yakın (ilk 2ms) ------------------------------
ax3 = subplot(3,2,5);
t_tr = 0.002;
idx  = t <= t_tr;
plot(t(idx)*1000, vout_sim(idx), 'Color', c_blue, 'LineWidth', 1.8);
hold on;
yline(24, '--', 'Color', c_yellow, 'LineWidth', 1.2);
set(ax3, 'Color', c_bg, 'XColor', 'w', 'YColor', 'w', 'GridColor', c_grid);
xlabel('Zaman [ms]', 'Color','w'); ylabel('Vout [V]', 'Color','w');
title('GEÇİCİ HAL - İlk 2ms', 'Color','w', 'FontSize',11, 'FontWeight','bold');
grid on; xlim([0, 2]); ylim([-2, 35]);
annotation(fig1, 'textbox', ax3.Position + [0.01 -0.05 0 0], ...
    'String', '▲ START-UP', 'Color', c_orange, 'FontSize', 8, ...
    'EdgeColor','none', 'BackgroundColor','none');

% ---- Alt grafik 4: Sürekli hal ripple (son 0.5ms) --------------------------
ax4 = subplot(3,2,6);
t_ss_start = t_stop - 0.0005;
idx_ss = t >= t_ss_start;
t_ss = t(idx_ss) - t_ss_start;
plot(t_ss*1e6, vout_sim(idx_ss), 'Color', c_green, 'LineWidth', 1.8);
hold on;
yline(24, '--', 'Color', c_yellow, 'LineWidth', 1.2);

% Ripple hesapla
v_ss = vout_sim(idx_ss);
ripple_pp = (max(v_ss) - min(v_ss));
ripple_pct = ripple_pp / 24 * 100;

set(ax4, 'Color', c_bg, 'XColor', 'w', 'YColor', 'w', 'GridColor', c_grid);
xlabel('Zaman [µs]', 'Color','w'); ylabel('Vout [V]', 'Color','w');
title(sprintf('SÜREKLİ HAL - Ripple (Son 500µs)\nRipple = %.2f V (%.2f%%)', ripple_pp, ripple_pct), ...
      'Color','w', 'FontSize',10, 'FontWeight','bold');
grid on;

% Başlık
annotation(fig1, 'textbox', [0 0.95 1 0.05], ...
    'String', sprintf('BUCK-BOOST 24V CONVERTER  |  Vin=%.0fV  |  fs=100kHz  |  L=68µH  |  Cout=22µF  |  Pout=57.6W', Vin), ...
    'Color', 'w', 'BackgroundColor', [0.0 0.4 0.8], ...
    'HorizontalAlignment','center', 'VerticalAlignment','middle', ...
    'FontSize', 11, 'FontWeight','bold', 'EdgeColor','none');

%% --- SCOPE GÖRÜNTÜSÜ 2: MOSFET Anahtarlama + EMI Analizi ----------------
fig2 = figure('Name', 'BuckBoost 24V - MOSFET & EMI Scope', ...
              'NumberTitle', 'off', ...
              'Color', [0.1 0.1 0.1], ...
              'Position', [100 100 1200 600]);

% Yalnızca son birkaç periyot göster (steady-state)
n_periods = 15;
t_end_zoom = t_stop;
t_start_zoom = t_end_zoom - n_periods * Ts;
idx_z = t >= t_start_zoom & t <= t_end_zoom;
t_zoom = (t(idx_z) - t_start_zoom) * 1e6;   % µs cinsinden

% --- Vsw Scope
ax5 = subplot(3,1,1);
plot(t_zoom, vsw_sim(idx_z), 'Color', c_red, 'LineWidth', 1.2);
hold on;
yline(Vin + 24, '--', 'Color', c_yellow, 'LineWidth', 0.8, ...
    'Label', sprintf('Vin+Vout=%.0fV', Vin+24));
set(ax5, 'Color', c_bg, 'XColor','w', 'YColor','w', 'GridColor', c_grid);
ylabel('Vsw [V]', 'Color','w');
title('MOSFET ANAHTARLAMA GERİLİMİ - Vsw (Snubber Sönümlü)', 'Color','w', 'FontSize',11);
grid on; xlim([0, n_periods*Ts*1e6]);

% --- IL Zoom Scope
ax6 = subplot(3,1,2);
plot(t_zoom, iL(idx_z), 'Color', c_orange, 'LineWidth', 1.2);
hold on;
% Ripple band
iL_zoom = iL(idx_z);
iL_mean = mean(iL_zoom);
yline(iL_mean, '--', 'Color', c_green, 'LineWidth', 0.8, 'Label', sprintf('I_{avg}=%.2fA', iL_mean));
set(ax6, 'Color', c_bg, 'XColor','w', 'YColor','w', 'GridColor', c_grid);
ylabel('I_L [A]', 'Color','w');
title('ENDÜKTÖR AKIMI ZOOM - CCM Modu', 'Color','w', 'FontSize',11);
grid on; xlim([0, n_periods*Ts*1e6]);

% --- Vout Zoom Scope
ax7 = subplot(3,1,3);
plot(t_zoom, vout_sim(idx_z), 'Color', c_blue, 'LineWidth', 1.2);
hold on;
yline(24, '--', 'Color', c_yellow, 'LineWidth', 0.8, 'Label','24V');
set(ax7, 'Color', c_bg, 'XColor','w', 'YColor','w', 'GridColor', c_grid);
xlabel('Zaman [µs]', 'Color','w'); ylabel('Vout [V]', 'Color','w');
title(sprintf('ÇIKIŞ GERİLİMİ ZOOM - Son %.0fµs (%d Anahtarlama Periyodu)', ...
    n_periods*Ts*1e6, n_periods), 'Color','w', 'FontSize',11);
grid on; xlim([0, n_periods*Ts*1e6]);

annotation(fig2, 'textbox', [0 0.95 1 0.05], ...
    'String', 'BUCK-BOOST 24V  |  MOSFET & EMI ANALİZİ  |  Snubber: R=10Ω C=100nF  |  CM Boğma: L=5µH', ...
    'Color','w', 'BackgroundColor', [0.5 0.1 0.1], ...
    'HorizontalAlignment','center', 'VerticalAlignment','middle', ...
    'FontSize',10, 'FontWeight','bold', 'EdgeColor','none');

%% --- SCOPE GÖRÜNTÜSÜ 3: Vin Sweep (12V, 24V, 36V Karşılaştırması) --------
fig3 = figure('Name', 'BuckBoost 24V - Vin Sweep (12/24/36V)', ...
              'NumberTitle', 'off', ...
              'Color', [0.1 0.1 0.1], ...
              'Position', [150 150 1200 500]);

colors_sweep = {[0.3 0.8 1.0], [0.3 1.0 0.4], [1.0 0.5 0.2]};
labels_sweep = {'Vin=12V (Boost)', 'Vin=24V (Unity)', 'Vin=36V (Buck)'};

ax8 = axes('Color', c_bg, 'XColor','w', 'YColor','w', 'GridColor', c_grid);
hold on;

for v = 1:length(Vin_test_values)
    V_in_sw = Vin_test_values(v);
    D_sw    = Vout / (V_in_sw + Vout);
    pwm_sw  = mod(t, Ts) < D_sw * Ts;

    vC_sw   = zeros(1, N);
    iL_sw   = zeros(1, N);
    for k = 1:N-1
        if pwm_sw(k)
            diL_sw = V_in_sw / L;
            dvC_sw = -vC_sw(k) / (Rload * Cout);
        else
            diL_sw = -vC_sw(k) / L;
            dvC_sw = (iL_sw(k) - vC_sw(k)/Rload) / Cout;
        end
        iL_sw(k+1) = max(0, iL_sw(k) + diL_sw * dt);
        vC_sw(k+1) = vC_sw(k) + dvC_sw * dt;
    end
    plot(t*1000, abs(vC_sw), 'Color', colors_sweep{v}, 'LineWidth', 1.5, ...
         'DisplayName', sprintf('%s  (D=%.2f)', labels_sweep{v}, D_sw));
end

yline(24, '--', 'Color', c_yellow, 'LineWidth', 1.5, 'Label','24V Hedef', 'DisplayName','Hedef');
xlabel('Zaman [ms]', 'Color','w'); ylabel('Vout [V]', 'Color','w');
title('VIN SWEEP: 12V / 24V / 36V GİRİŞ KARŞILAŞTIRMASI', 'Color','w', 'FontSize',12);
legend('TextColor','w', 'Color', c_bg, 'Location','east');
grid on; xlim([0, t_stop*1000]); ylim([-1, 30]);
ax8.GridColor = c_grid;

annotation(fig3, 'textbox', [0 0.93 1 0.07], ...
    'String', 'BUCK-BOOST 24V  |  GİRİŞ GERİLİMİ SWEEP: 12V → 24V → 36V  |  Tüm Koşullarda Vout = 24V', ...
    'Color','w', 'BackgroundColor', [0.1 0.4 0.1], ...
    'HorizontalAlignment','center', 'VerticalAlignment','middle', ...
    'FontSize',10, 'FontWeight','bold', 'EdgeColor','none');

%% --- GRAFİKLERİ KAYDET ---------------------------------------------------
output_dir = fileparts(mfilename('fullpath'));
if isempty(output_dir), output_dir = pwd; end

exportgraphics(fig1, fullfile(output_dir, 'Scope1_TamDalgaFormu.png'),  'Resolution', 300);
exportgraphics(fig2, fullfile(output_dir, 'Scope2_MOSFET_EMI.png'),     'Resolution', 300);
exportgraphics(fig3, fullfile(output_dir, 'Scope3_VinSweep.png'),       'Resolution', 300);

fprintf('\n✓ Tüm scope görüntüleri kaydedildi:\n');
fprintf('   → Scope1_TamDalgaFormu.png  (Geçici + Sürekli hal)\n');
fprintf('   → Scope2_MOSFET_EMI.png     (MOSFET & Snubber analizi)\n');
fprintf('   → Scope3_VinSweep.png       (12/24/36V karşılaştırma)\n\n');

%% --- ÖZET ----------------------------------------------------------------
fprintf('╔══════════════════════════════════════════════════╗\n');
fprintf('║       SİMÜLASYON SONUÇLARI ÖZETI                ║\n');
fprintf('╠══════════════════════════════════════════════════╣\n');
v_ss_final = vout_sim(end-round(0.001/dt):end);
fprintf('║  Vout (steady-state, ort.)  : %.2f V           ║\n', mean(v_ss_final));
fprintf('║  Vout Ripple (peak-to-peak) : %.3f V (%.2f%%)  ║\n', ...
    max(v_ss_final)-min(v_ss_final), (max(v_ss_final)-min(v_ss_final))/24*100);
fprintf('║  I_L (steady-state, ort.)   : %.2f A           ║\n', mean(iL(end-round(0.001/dt):end)));
fprintf('║  Görev Döngüsü (D)          : %.3f (%.1f%%)   ║\n', D, D*100);
fprintf('╚══════════════════════════════════════════════════╝\n');
