# 24 V Buck-Boost Converter with EMI Filtering (Simscape Electrical)

Script-built Simscape Electrical model of a non-isolated buck-boost converter that regulates 24 V from a 12–36 V input at 100 kHz.

*12–36 V girişten 24 V çıkış veren buck-boost dönüştürücünün Simscape modeli; model betikle kuruluyor. Kod yorumları Türkçedir.*

## Contents

| File | Purpose |
|---|---|
| `BUILD_BuckBoost_24V.m` | Builds the `.slx` model from code (libraries, blocks, port connections). |
| `BuckBoost_24V_Professional.m` | Extended version with EMI/EMC parts: input LC filter, MOSFET RC snubber, common-mode choke, low-ESR output capacitor. |
| `BuckBoost_24V_Simulink.m`, `RunAndPlot_BuckBoost.m` | Run the simulation and log Vout, inductor current, switch voltage and filtered input. |
| `buck_boost_sim.py`, `generate_scope_plots.py` | Python reference simulation and plotting of the same waveforms. |
| `figures/` | Transient/steady-state output, inductor current (CCM), MOSFET switching node, input voltage sweep. |

## Run

```matlab
Vin = 24;                 % 12..36 V
BUILD_BuckBoost_24V
RunAndPlot_BuckBoost
```

Requires Simscape and Simscape Electrical.

## Author

Semih Ruşen Ünüvar — [linkedin.com/in/ruschen](https://linkedin.com/in/ruschen)
