# BR01 best-response search

## 1. Provenance

- search seed: 1112690481; smoke: 0; f (permille): 1000
- params: ablation_groups=8, gens=7, n_a=320, polish_cap=82, refine=[1, 100], screen=[1, 40], train=[1, 200], validate=[1001, 1500]
- seed-games used: 42320 of 80000 (reference re-runs, not charged: 4900); stop reason: complete
- selection seeds: max seen 200 (train 1-200); validate seeds 1001-1500 (min seen 1001)
- cfg hash: 603bb5fd24f34aea; reference source: exact presets re-run on the validate seeds under the knob config (br00 report is defaults only)
- knobs: reinforce_gain=10
- role bots (C, P, A): conservative, political_v3, aggressive_v5
- warm genomes added to stage A: 3b5913dd18462c28, c19ee0e981aec7b6, dfbbc2a4adfef001, 595ec3886628c5ba, a8b8e736f96f8908, 28b65316b705a612, df0ad3284f6fd27e
- finalist 85793c1928ca017d (max_median,max_p90,max_mean,max_p10_safe,max_lowloss) state_hash (first train seed): 1b47127b9fc6862960fc5fa4b64daa848bd5a811f875274c1e04e568ce30d626
- finalist c01b21e6fa8353f6 (max_median,max_mean,max_lowloss) state_hash (first train seed): bd07595c98f2840808ccc8a85a4651e6f2b083fd81cc1f935f32656cb215edde
- finalist 48769dc9893046c1 (max_median,max_p90,max_mean) state_hash (first train seed): 85bf32494cd7c2ef0d467f00b5601f1455e154f6cb7c92e56d7c3dc4628e8785
- finalist dfbbc2a4adfef001 (max_p90) state_hash (first train seed): 565dac87f28b926d4a5126756c50f6c74cc42e5a63b1983486ce07315b2cf1ac
- finalist 28b65316b705a612 (max_p10_safe) state_hash (first train seed): 344458be4cfecfa182a2b287bfaa9bd53d98fa117a3fa9a7e18766b7f7b289c6
- finalist a8b8e736f96f8908 (max_p10_safe) state_hash (first train seed): c837f5e77b2bf31079a828e22a68f881cbb762be70b83bdcfa8766993f31ef14
- finalist 3b5913dd18462c28 (max_lowloss) state_hash (first train seed): 2ff5c36bf399ec99b1276fd0fb4326e7117c3d686e74d52d36b09bf1d856adc5

## 2. Reference table (role bots and sentinels e/f)

- train 1-200: conservative n=200 mean=94516 median=95064 p10=90729 p90=97037 max=98375 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- train 1-200: political_v3 n=200 mean=161850 median=162475 p10=155218 p90=166901 max=169585 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- train 1-200: aggressive_v5 n=200 mean=144716 median=158278 p10=79785 p90=190277 max=219602 surv_bp=9600 loss_n=8 divest_bp=5850 margin_bp=1750
- train 1-200: sentinel_e n=200 mean=120146 median=120890 p10=114390 p90=124355 max=126280 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- train 1-200: sentinel_f n=200 mean=120986 median=129759 p10=75759 p90=150010 max=157570 surv_bp=10000 loss_n=0 divest_bp=5250 margin_bp=1700
- train 1-200: political_v2 n=200 mean=127104 median=128692 p10=115900 p90=137330 max=144867 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- train 1-200: aggressive_v4 n=200 mean=92806 median=96559 p10=73747 p90=115277 max=155040 surv_bp=9400 loss_n=12 divest_bp=8650 margin_bp=750
- validate 1001-1500: conservative n=500 mean=94281 median=94767 p10=90725 p90=96859 max=98321 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- validate 1001-1500: political_v3 n=500 mean=161612 median=161955 p10=155903 p90=167013 max=170229 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- validate 1001-1500: aggressive_v5 n=500 mean=147559 median=153892 p10=90160 p90=194388 max=219319 surv_bp=9800 loss_n=10 divest_bp=5660 margin_bp=1440
- validate 1001-1500: sentinel_e n=500 mean=120036 median=120868 p10=114350 p90=124204 max=125942 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- validate 1001-1500: sentinel_f n=500 mean=123597 median=131716 p10=77189 p90=151907 max=158887 surv_bp=9940 loss_n=3 divest_bp=4880 margin_bp=1320
- validate 1001-1500: political_v2 n=500 mean=127393 median=128845 p10=116192 p90=137092 max=144903 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- validate 1001-1500: aggressive_v4 n=500 mean=95575 median=97654 p10=79676 p90=118038 max=171120 surv_bp=9580 loss_n=21 divest_bp=8780 margin_bp=640

## 3. Objective winners

### max_median (genome 85793c1928ca017d, stage B2)

- plan: takeovers C2 from Q2, C3 from Q11, C4 from Q11; no buys after Q3; seat-2 heat cap 60; seat 3 of controlled firms; reserve 1000; borrow shortfall (LTV use 8000 bp); repay from Q1; stance early Pred/Goug/Goug/Pred, late Goug/Stan/Pred/Pred from Q11; Standard while heat >= 30; offices: Senate; lobby 2000 until Q10; retainers on offices mask 3; reinforce below loyalty 80; audit highest-share while heat <= 40; quash at heat >= 40; subsidy at heat <= 65 from Q9; PR at current heat >= 70; events priced (heat price 200, influence price 500); action order P0 (conservative order)
- train: n=200 mean=172367 median=177328 p10=143563 p90=190809 max=200494 surv_bp=10000 loss_n=0 divest_bp=550 margin_bp=0
- validate: n=500 mean=170641 median=176130 p10=142583 p90=189926 max=202928 surv_bp=10000 loss_n=0 divest_bp=380 margin_bp=0
- ratios of validate median / P90 / mean: vs political_v3 108.7% 113.7% 105.5%; vs aggressive_v5 114.4% 97.7% 115.6%; vs conservative 185.8% 196.0% 180.9%
- skill gap (informational): validate median is 136.6% of political_v2
- paired vs political_v2 on 500 seeds: wins 490, ties 0, losses 10
- paired vs aggressive_v4 on 500 seeds: wins 495, ties 0, losses 5
- paired vs political_v3 on 500 seeds: wins 362, ties 0, losses 138
- paired vs aggressive_v5 on 500 seeds: wins 340, ties 0, losses 160

### max_p90 (genome 48769dc9893046c1, stage B2)

- plan: takeovers C2 from Q1, C3 from Q1; no buys after Q11; seat 3 of controlled firms; reserve 3000; borrow max room (LTV use 10000 bp); stance early Stan/Stan/Stan/Stan, late Goug/Goug/Goug/Goug from Q11; retainers on offices mask 1; PR at projected heat >= 70; events political; action order P0 (conservative order)
- train: n=200 mean=155322 median=167198 p10=79268 p90=206979 max=228771 surv_bp=9850 loss_n=3 divest_bp=2650 margin_bp=2250
- validate: n=500 mean=154496 median=164327 p10=83337 p90=204450 max=220748 surv_bp=9800 loss_n=10 divest_bp=2480 margin_bp=1960
- ratios of validate median / P90 / mean: vs political_v3 101.4% 122.4% 95.5%; vs aggressive_v5 106.7% 105.1% 104.7%; vs conservative 173.4% 211.0% 163.8%
- skill gap (informational): validate median is 127.5% of political_v2
- paired vs political_v2 on 500 seeds: wins 383, ties 0, losses 117
- paired vs aggressive_v4 on 500 seeds: wins 419, ties 0, losses 81
- paired vs political_v3 on 500 seeds: wins 259, ties 0, losses 241
- paired vs aggressive_v5 on 500 seeds: wins 276, ties 1, losses 223

### max_mean (genome 85793c1928ca017d, stage B2)

- plan: takeovers C2 from Q2, C3 from Q11, C4 from Q11; no buys after Q3; seat-2 heat cap 60; seat 3 of controlled firms; reserve 1000; borrow shortfall (LTV use 8000 bp); repay from Q1; stance early Pred/Goug/Goug/Pred, late Goug/Stan/Pred/Pred from Q11; Standard while heat >= 30; offices: Senate; lobby 2000 until Q10; retainers on offices mask 3; reinforce below loyalty 80; audit highest-share while heat <= 40; quash at heat >= 40; subsidy at heat <= 65 from Q9; PR at current heat >= 70; events priced (heat price 200, influence price 500); action order P0 (conservative order)
- train: n=200 mean=172367 median=177328 p10=143563 p90=190809 max=200494 surv_bp=10000 loss_n=0 divest_bp=550 margin_bp=0
- validate: n=500 mean=170641 median=176130 p10=142583 p90=189926 max=202928 surv_bp=10000 loss_n=0 divest_bp=380 margin_bp=0
- ratios of validate median / P90 / mean: vs political_v3 108.7% 113.7% 105.5%; vs aggressive_v5 114.4% 97.7% 115.6%; vs conservative 185.8% 196.0% 180.9%
- skill gap (informational): validate median is 136.6% of political_v2
- paired vs political_v2 on 500 seeds: wins 490, ties 0, losses 10
- paired vs aggressive_v4 on 500 seeds: wins 495, ties 0, losses 5
- paired vs political_v3 on 500 seeds: wins 362, ties 0, losses 138
- paired vs aggressive_v5 on 500 seeds: wins 340, ties 0, losses 160

### max_p10_safe (genome 85793c1928ca017d, stage B2)

- plan: takeovers C2 from Q2, C3 from Q11, C4 from Q11; no buys after Q3; seat-2 heat cap 60; seat 3 of controlled firms; reserve 1000; borrow shortfall (LTV use 8000 bp); repay from Q1; stance early Pred/Goug/Goug/Pred, late Goug/Stan/Pred/Pred from Q11; Standard while heat >= 30; offices: Senate; lobby 2000 until Q10; retainers on offices mask 3; reinforce below loyalty 80; audit highest-share while heat <= 40; quash at heat >= 40; subsidy at heat <= 65 from Q9; PR at current heat >= 70; events priced (heat price 200, influence price 500); action order P0 (conservative order)
- train: n=200 mean=172367 median=177328 p10=143563 p90=190809 max=200494 surv_bp=10000 loss_n=0 divest_bp=550 margin_bp=0
- validate: n=500 mean=170641 median=176130 p10=142583 p90=189926 max=202928 surv_bp=10000 loss_n=0 divest_bp=380 margin_bp=0
- ratios of validate median / P90 / mean: vs political_v3 108.7% 113.7% 105.5%; vs aggressive_v5 114.4% 97.7% 115.6%; vs conservative 185.8% 196.0% 180.9%
- skill gap (informational): validate median is 136.6% of political_v2
- paired vs political_v2 on 500 seeds: wins 490, ties 0, losses 10
- paired vs aggressive_v4 on 500 seeds: wins 495, ties 0, losses 5
- paired vs political_v3 on 500 seeds: wins 362, ties 0, losses 138
- paired vs aggressive_v5 on 500 seeds: wins 340, ties 0, losses 160

### max_lowloss (genome 85793c1928ca017d, stage B2)

- plan: takeovers C2 from Q2, C3 from Q11, C4 from Q11; no buys after Q3; seat-2 heat cap 60; seat 3 of controlled firms; reserve 1000; borrow shortfall (LTV use 8000 bp); repay from Q1; stance early Pred/Goug/Goug/Pred, late Goug/Stan/Pred/Pred from Q11; Standard while heat >= 30; offices: Senate; lobby 2000 until Q10; retainers on offices mask 3; reinforce below loyalty 80; audit highest-share while heat <= 40; quash at heat >= 40; subsidy at heat <= 65 from Q9; PR at current heat >= 70; events priced (heat price 200, influence price 500); action order P0 (conservative order)
- train: n=200 mean=172367 median=177328 p10=143563 p90=190809 max=200494 surv_bp=10000 loss_n=0 divest_bp=550 margin_bp=0
- validate: n=500 mean=170641 median=176130 p10=142583 p90=189926 max=202928 surv_bp=10000 loss_n=0 divest_bp=380 margin_bp=0
- ratios of validate median / P90 / mean: vs political_v3 108.7% 113.7% 105.5%; vs aggressive_v5 114.4% 97.7% 115.6%; vs conservative 185.8% 196.0% 180.9%
- skill gap (informational): validate median is 136.6% of political_v2
- paired vs political_v2 on 500 seeds: wins 490, ties 0, losses 10
- paired vs aggressive_v4 on 500 seeds: wins 495, ties 0, losses 5
- paired vs political_v3 on 500 seeds: wins 362, ties 0, losses 138
- paired vs aggressive_v5 on 500 seeds: wins 340, ties 0, losses 160

## 4. Classification (validate seeds; thresholds in classify.THRESH)

| id | finalist | condition | measured | threshold | result |
|---|---|---|---|---|---|
| RED-1 | 85793c1928ca017d | survival >= 98% and 100*median >= 110*P_med | surv_n=500/500 median=176130 P_med=161955 | median >= 110% of P_med | no |
| RED-2 | 85793c1928ca017d | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=0 median=176130 p90=189926 p10=142583 (P 161955/167013/155903) | all four hold | no |
| RED-3 | 85793c1928ca017d | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=0 p10=142583 p90=189926 mean=170641 (P med 161955 p90 167013 mean 161612) | any of the three | no |
| RED-4 | 85793c1928ca017d | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=0 divest_bp=380 p10=142583 max=202928 median=176130 (C p10 90725; A max 219319 med 153892) | all five hold | no |
| AMB-1 | 85793c1928ca017d | survival >= 98% and 100*median >= 103*P_med | surv_n=500/500 median=176130 P_med=161955 | median >= 103% of P_med | TRIGGERED |
| AMB-4 | 85793c1928ca017d | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=0 divest_bp=380 median=176130 p90=189926 max=202928 (A loss 10 med 153892 p90 194388 max 219319) | all four hold | no |
| AMB-5 | 85793c1928ca017d | |train median - validate median| > 5% of train median | train=177328 validate=176130 gap=1198 | 100*gap > 5*train | no |
| AMB-2 | 85793c1928ca017d | max_median winner: no office in >= 50% of runs or median AP actions <= 4 | no_office_n=41/500 ap_median=18 | no_office >= 50% or ap_median <= 4 | no |
| RED-1 | c01b21e6fa8353f6 | survival >= 98% and 100*median >= 110*P_med | surv_n=500/500 median=168290 P_med=161955 | median >= 110% of P_med | no |
| RED-2 | c01b21e6fa8353f6 | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=0 median=168290 p90=183709 p10=131233 (P 161955/167013/155903) | all four hold | no |
| RED-3 | c01b21e6fa8353f6 | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=0 p10=131233 p90=183709 mean=164592 (P med 161955 p90 167013 mean 161612) | any of the three | no |
| RED-4 | c01b21e6fa8353f6 | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=0 divest_bp=760 p10=131233 max=193983 median=168290 (C p10 90725; A max 219319 med 153892) | all five hold | no |
| AMB-1 | c01b21e6fa8353f6 | survival >= 98% and 100*median >= 103*P_med | surv_n=500/500 median=168290 P_med=161955 | median >= 103% of P_med | TRIGGERED |
| AMB-4 | c01b21e6fa8353f6 | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=0 divest_bp=760 median=168290 p90=183709 max=193983 (A loss 10 med 153892 p90 194388 max 219319) | all four hold | no |
| AMB-5 | c01b21e6fa8353f6 | |train median - validate median| > 5% of train median | train=169125 validate=168290 gap=835 | 100*gap > 5*train | no |
| RED-1 | 48769dc9893046c1 | survival >= 98% and 100*median >= 110*P_med | surv_n=490/500 median=164327 P_med=161955 | median >= 110% of P_med | no |
| RED-2 | 48769dc9893046c1 | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=10 median=164327 p90=204450 p10=83337 (P 161955/167013/155903) | all four hold | no |
| RED-3 | 48769dc9893046c1 | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=10 p10=83337 p90=204450 mean=154496 (P med 161955 p90 167013 mean 161612) | any of the three | no |
| RED-4 | 48769dc9893046c1 | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=10 divest_bp=2480 p10=83337 max=220748 median=164327 (C p10 90725; A max 219319 med 153892) | all five hold | no |
| AMB-1 | 48769dc9893046c1 | survival >= 98% and 100*median >= 103*P_med | surv_n=490/500 median=164327 P_med=161955 | median >= 103% of P_med | no |
| AMB-4 | 48769dc9893046c1 | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=10 divest_bp=2480 median=164327 p90=204450 max=220748 (A loss 10 med 153892 p90 194388 max 219319) | all four hold | no |
| AMB-5 | 48769dc9893046c1 | |train median - validate median| > 5% of train median | train=167198 validate=164327 gap=2871 | 100*gap > 5*train | no |
| RED-1 | dfbbc2a4adfef001 | survival >= 98% and 100*median >= 110*P_med | surv_n=490/500 median=151391 P_med=161955 | median >= 110% of P_med | no |
| RED-2 | dfbbc2a4adfef001 | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=10 median=151391 p90=192884 p10=90160 (P 161955/167013/155903) | all four hold | no |
| RED-3 | dfbbc2a4adfef001 | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=10 p10=90160 p90=192884 mean=146062 (P med 161955 p90 167013 mean 161612) | any of the three | no |
| RED-4 | dfbbc2a4adfef001 | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=10 divest_bp=5820 p10=90160 max=219319 median=151391 (C p10 90725; A max 219319 med 153892) | all five hold | no |
| AMB-1 | dfbbc2a4adfef001 | survival >= 98% and 100*median >= 103*P_med | surv_n=490/500 median=151391 P_med=161955 | median >= 103% of P_med | no |
| AMB-4 | dfbbc2a4adfef001 | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=10 divest_bp=5820 median=151391 p90=192884 max=219319 (A loss 10 med 153892 p90 194388 max 219319) | all four hold | no |
| AMB-5 | dfbbc2a4adfef001 | |train median - validate median| > 5% of train median | train=152847 validate=151391 gap=1456 | 100*gap > 5*train | no |
| RED-1 | 28b65316b705a612 | survival >= 98% and 100*median >= 110*P_med | surv_n=500/500 median=145350 P_med=161955 | median >= 110% of P_med | no |
| RED-2 | 28b65316b705a612 | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=0 median=145350 p90=149977 p10=138898 (P 161955/167013/155903) | all four hold | no |
| RED-3 | 28b65316b705a612 | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=0 p10=138898 p90=149977 mean=145173 (P med 161955 p90 167013 mean 161612) | any of the three | no |
| RED-4 | 28b65316b705a612 | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=0 divest_bp=0 p10=138898 max=157191 median=145350 (C p10 90725; A max 219319 med 153892) | all five hold | no |
| AMB-1 | 28b65316b705a612 | survival >= 98% and 100*median >= 103*P_med | surv_n=500/500 median=145350 P_med=161955 | median >= 103% of P_med | no |
| AMB-4 | 28b65316b705a612 | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=0 divest_bp=0 median=145350 p90=149977 max=157191 (A loss 10 med 153892 p90 194388 max 219319) | all four hold | no |
| AMB-5 | 28b65316b705a612 | |train median - validate median| > 5% of train median | train=146051 validate=145350 gap=701 | 100*gap > 5*train | no |
| RED-1 | a8b8e736f96f8908 | survival >= 98% and 100*median >= 110*P_med | surv_n=500/500 median=145912 P_med=161955 | median >= 110% of P_med | no |
| RED-2 | a8b8e736f96f8908 | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=0 median=145912 p90=153033 p10=136172 (P 161955/167013/155903) | all four hold | no |
| RED-3 | a8b8e736f96f8908 | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=0 p10=136172 p90=153033 mean=144858 (P med 161955 p90 167013 mean 161612) | any of the three | no |
| RED-4 | a8b8e736f96f8908 | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=0 divest_bp=0 p10=136172 max=161235 median=145912 (C p10 90725; A max 219319 med 153892) | all five hold | no |
| AMB-1 | a8b8e736f96f8908 | survival >= 98% and 100*median >= 103*P_med | surv_n=500/500 median=145912 P_med=161955 | median >= 103% of P_med | no |
| AMB-4 | a8b8e736f96f8908 | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=0 divest_bp=0 median=145912 p90=153033 max=161235 (A loss 10 med 153892 p90 194388 max 219319) | all four hold | no |
| AMB-5 | a8b8e736f96f8908 | |train median - validate median| > 5% of train median | train=146201 validate=145912 gap=289 | 100*gap > 5*train | no |
| RED-1 | 3b5913dd18462c28 | survival >= 98% and 100*median >= 110*P_med | surv_n=500/500 median=149447 P_med=161955 | median >= 110% of P_med | no |
| RED-2 | 3b5913dd18462c28 | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=0 median=149447 p90=156442 p10=127285 (P 161955/167013/155903) | all four hold | no |
| RED-3 | 3b5913dd18462c28 | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=0 p10=127285 p90=156442 mean=146531 (P med 161955 p90 167013 mean 161612) | any of the three | no |
| RED-4 | 3b5913dd18462c28 | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=0 divest_bp=1540 p10=127285 max=163220 median=149447 (C p10 90725; A max 219319 med 153892) | all five hold | no |
| AMB-1 | 3b5913dd18462c28 | survival >= 98% and 100*median >= 103*P_med | surv_n=500/500 median=149447 P_med=161955 | median >= 103% of P_med | no |
| AMB-4 | 3b5913dd18462c28 | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=0 divest_bp=1540 median=149447 p90=156442 max=163220 (A loss 10 med 153892 p90 194388 max 219319) | all four hold | no |
| AMB-5 | 3b5913dd18462c28 | |train median - validate median| > 5% of train median | train=149608 validate=149447 gap=161 | 100*gap > 5*train | no |
| AMB-3 | 85793c1928ca017d | ablating 'extra_takeovers' drops the train median by >= 10% | base=177328 ablated=177328 drop=0 | 100*drop >= 10*base | no |
| AMB-3 | 85793c1928ca017d | ablating 'seat3' drops the train median by >= 10% | base=177328 ablated=145619 drop=31709 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | 85793c1928ca017d | ablating 'borrowing' drops the train median by >= 10% | base=177328 ablated=161851 drop=15477 | 100*drop >= 10*base | no |
| AMB-3 | 85793c1928ca017d | ablating 'repay' drops the train median by >= 10% | base=177328 ablated=165890 drop=11438 | 100*drop >= 10*base | no |
| AMB-3 | 85793c1928ca017d | ablating 'stance' drops the train median by >= 10% | base=177328 ablated=181315 drop=-3987 | 100*drop >= 10*base | no |
| AMB-3 | 85793c1928ca017d | ablating 'offices' drops the train median by >= 10% | base=177328 ablated=133697 drop=43631 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | 85793c1928ca017d | ablating 'reinforce' drops the train median by >= 10% | base=177328 ablated=180080 drop=-2752 | 100*drop >= 10*base | no |
| AMB-3 | 85793c1928ca017d | ablating 'subsidy' drops the train median by >= 10% | base=177328 ablated=161872 drop=15456 | 100*drop >= 10*base | no |
| AMB-3 | 48769dc9893046c1 | ablating 'extra_takeovers' drops the train median by >= 10% | base=167198 ablated=147278 drop=19920 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | 48769dc9893046c1 | ablating 'seat3' drops the train median by >= 10% | base=167198 ablated=159100 drop=8098 | 100*drop >= 10*base | no |
| AMB-3 | 48769dc9893046c1 | ablating 'borrowing' drops the train median by >= 10% | base=167198 ablated=125975 drop=41223 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | 48769dc9893046c1 | ablating 'stance' drops the train median by >= 10% | base=167198 ablated=134609 drop=32589 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | 48769dc9893046c1 | ablating 'pr' drops the train median by >= 10% | base=167198 ablated=150627 drop=16571 | 100*drop >= 10*base | no |
| AMB-3 | 48769dc9893046c1 | ablating 'event_rule' drops the train median by >= 10% | base=167198 ablated=164483 drop=2715 | 100*drop >= 10*base | no |
| INC-1 | - | train max_median winner >= max(P_med, sentinel_f_med) on the same seeds | winner=177328 need=162475 | winner median >= 162475 | no |
| INC-2 | - | every exact preset reproduces its scripted bot | presets_ok=True | all exact | no |
| INC-3 | - | at least one finalist was validated | validated=7 | >= 1 | no |
| INC-4 | - | role-bot validate stats match the br00 reference report (when comparable) | refs_ok=True | match | no |

## 5. Ablation (train seeds, one lever neutralised at a time)

| winner | objectives | lever | median delta | P90 delta | loss delta | base median |
|---|---|---|---:|---:|---:|---:|
| 85793c1928ca017d | max_median,max_mean,max_p10_safe,max_lowloss | extra_takeovers | 0 | 0 | 0 | 177328 |
| 85793c1928ca017d | max_median,max_mean,max_p10_safe,max_lowloss | seat3 | -31709 | -37817 | 0 | 177328 |
| 85793c1928ca017d | max_median,max_mean,max_p10_safe,max_lowloss | borrowing | -15477 | -21133 | 0 | 177328 |
| 85793c1928ca017d | max_median,max_mean,max_p10_safe,max_lowloss | repay | -11438 | -16052 | 0 | 177328 |
| 85793c1928ca017d | max_median,max_mean,max_p10_safe,max_lowloss | stance | 3987 | -1637 | 0 | 177328 |
| 85793c1928ca017d | max_median,max_mean,max_p10_safe,max_lowloss | offices | -43631 | -52019 | 0 | 177328 |
| 85793c1928ca017d | max_median,max_mean,max_p10_safe,max_lowloss | reinforce | 2752 | 4810 | 0 | 177328 |
| 85793c1928ca017d | max_median,max_mean,max_p10_safe,max_lowloss | subsidy | -15456 | -18632 | 0 | 177328 |
| 48769dc9893046c1 | max_p90 | extra_takeovers | -19920 | -50783 | -3 | 167198 |
| 48769dc9893046c1 | max_p90 | seat3 | -8098 | -21601 | 0 | 167198 |
| 48769dc9893046c1 | max_p90 | borrowing | -41223 | -66166 | -3 | 167198 |
| 48769dc9893046c1 | max_p90 | stance | -32589 | -50367 | -3 | 167198 |
| 48769dc9893046c1 | max_p90 | pr | -16571 | -9940 | 1 | 167198 |
| 48769dc9893046c1 | max_p90 | event_rule | -2715 | -17328 | -1 | 167198 |

## 6. Behaviour summary per winner (validate seeds when run, else n/a; per-run averages)

- max_median: controlled firms at end 1.75; offices captured 0.91; PR 0.47, Quash 0.00, Subsidy 1.82, Reinforce 2.86 uses; divest 380 bp; margin-call 0 bp; max heat 66.24; final debt 0.00
- max_p90: controlled firms at end 2.38; offices captured 0.00; PR 0.94, Quash 0.00, Subsidy 0.00, Reinforce 0.00 uses; divest 2480 bp; margin-call 1960 bp; max heat 53.19; final debt 87924.26
- max_mean: controlled firms at end 1.75; offices captured 0.91; PR 0.47, Quash 0.00, Subsidy 1.82, Reinforce 2.86 uses; divest 380 bp; margin-call 0 bp; max heat 66.24; final debt 0.00
- max_p10_safe: controlled firms at end 1.75; offices captured 0.91; PR 0.47, Quash 0.00, Subsidy 1.82, Reinforce 2.86 uses; divest 380 bp; margin-call 0 bp; max heat 66.24; final debt 0.00
- max_lowloss: controlled firms at end 1.75; offices captured 0.91; PR 0.47, Quash 0.00, Subsidy 1.82, Reinforce 2.86 uses; divest 380 bp; margin-call 0 bp; max heat 66.24; final debt 0.00

## 7. Search trace summary

- {"best": {"max_lowloss": [1, 151024, 121934], "max_mean": [150987, 158278], "max_median": [158278, 84017, 150987], "max_p10_safe": [1, 138047, 147037], "max_p90": [188055, 158278]}, "genomes": 323, "seeds": "1-40", "stage": "A"}
- {"best": {"max_lowloss": [1, 149608, 124889], "max_mean": [146165, 149608], "max_median": [152847, 78223, 141793], "max_p10_safe": [1, 139104, 146051], "max_p90": [190101, 152847]}, "genomes": 15, "seeds": "1-200", "stage": "B"}
- {"final": [168012, 78223, 154541], "generations": [{"accepted": false, "after": [154439, 73424, 144076], "before": [154439, 73424, 144076], "evaluated": 8, "gen": 1}, {"accepted": true, "after": [162798, 72683, 145505], "before": [154439, 73424, 144076], "evaluated": 8, "gen": 2}, {"accepted": true, "after": [168012, 78223, 154541], "before": [162798, 72683, 145505], "evaluated": 8, "gen": 3}, {"accepted": false, "after": [168012, 78223, 154541], "before": [168012, 78223, 154541], "evaluated": 8, "gen": 4}, {"accepted": false, "after": [168012, 78223, 154541], "before": [168012, 78223, 154541], "evaluated": 8, "gen": 5}], "objective": "max_median", "stage": "C", "stop": "streak"}
- {"final": [188055, 154439], "generations": [{"accepted": false, "after": [188055, 154439], "before": [188055, 154439], "evaluated": 8, "gen": 1}, {"accepted": false, "after": [188055, 154439], "before": [188055, 154439], "evaluated": 8, "gen": 2}], "objective": "max_p90", "stage": "C", "stop": "streak"}
- {"final": [165328, 169792], "generations": [{"accepted": false, "after": [145660, 150157], "before": [145660, 150157], "evaluated": 8, "gen": 1}, {"accepted": true, "after": [146630, 151024], "before": [145660, 150157], "evaluated": 8, "gen": 2}, {"accepted": false, "after": [146630, 151024], "before": [146630, 151024], "evaluated": 8, "gen": 3}, {"accepted": true, "after": [155394, 159525], "before": [146630, 151024], "evaluated": 8, "gen": 4}, {"accepted": false, "after": [155394, 159525], "before": [155394, 159525], "evaluated": 8, "gen": 5}, {"accepted": true, "after": [158365, 164113], "before": [155394, 159525], "evaluated": 8, "gen": 6}, {"accepted": true, "after": [165328, 169792], "before": [158365, 164113], "evaluated": 8, "gen": 7}], "objective": "max_mean", "stage": "C", "stop": "generations"}
- {"final": [1, 139763, 146229], "generations": [{"accepted": false, "after": [1, 139763, 146229], "before": [1, 139763, 146229], "evaluated": 8, "gen": 1}, {"accepted": false, "after": [1, 139763, 146229], "before": [1, 139763, 146229], "evaluated": 8, "gen": 2}], "objective": "max_p10_safe", "stage": "C", "stop": "streak"}
- {"final": [1, 177430, 140191], "generations": [{"accepted": true, "after": [1, 151024, 122572], "before": [1, 150157, 122331], "evaluated": 8, "gen": 1}, {"accepted": false, "after": [1, 151024, 122572], "before": [1, 151024, 122572], "evaluated": 8, "gen": 2}, {"accepted": true, "after": [1, 169543, 146116], "before": [1, 151024, 122572], "evaluated": 8, "gen": 3}, {"accepted": false, "after": [1, 169543, 146116], "before": [1, 169543, 146116], "evaluated": 8, "gen": 4}, {"accepted": true, "after": [1, 177036, 139903], "before": [1, 169543, 146116], "evaluated": 8, "gen": 5}, {"accepted": false, "after": [1, 177036, 139903], "before": [1, 177036, 139903], "evaluated": 8, "gen": 6}, {"accepted": true, "after": [1, 177430, 140191], "before": [1, 177036, 139903], "evaluated": 8, "gen": 7}], "objective": "max_lowloss", "stage": "C", "stop": "streak"}
- {"after": [176268, 76523, 160933], "before": [168012, 78223, 154541], "improved": true, "neighbours": 50, "stage": "C'"}
- {"finalists": 7, "pool": 18, "seeds": "1-200", "stage": "B2"}
- {"finalists": 7, "seeds": "1001-1500", "stage": "D", "validated": 7}
- {"levers_ablated": 14, "seeds": "1-200", "stage": "E"}

## 8. Preset reproduction check

- CONSERVATIVE vs conservative on seeds 1-3: exact
- SENTINEL_E vs sentinel_e on seeds 1-3: exact
- SENTINEL_F vs sentinel_f on seeds 1-3: exact
- AGGRESSIVE_V4 vs aggressive_v4 on seeds 1-3: exact
- POLITICAL_V2 vs political_v2 on seeds 1-3: exact
- POLITICAL_V3 vs political_v3 on seeds 1-3: exact
- AGGRESSIVE_V5 vs aggressive_v5 on seeds 1-3: exact

## 9. Role-swap verdicts (informational; M6 not run)

Slots (safe, political, aggressive): conservative, BR:max_median, BR:max_p90

| id | check | measured | threshold | result |
|---|---|---|---|---|
| M1 | Conservative survival | 100.00% | >= 98.00% | PASS |
| M1 | Conservative-role P90 lowest of 3 (ties count; M1 rewritten by PO decision after the diagnosis) | C=96859 P=189926 A=204450 | C <= P and C <= A | PASS |
| M1 | Conservative-role max lowest of 3 (ties count; M1 rewritten by PO decision) | C=98321 P=202928 A=220748 | C <= P and C <= A | PASS |
| M1 | Conservative-role median between 50% and 80% of political-role median (PO decision 7) | C=94767 P=176130 (100xC=9476700, 50xP=8806500, 80xP=14090400) | 50*P <= 100*C <= 80*P (inclusive) | PASS |
| M2 | Political median highest of 3 (ties count) | C=94767 P=176130 A=164327 | P >= C and P >= A | PASS |
| M2 | Political survival | 100.00% | >= 90.00% | PASS |
| M2 | Political P10 vs Conservative P10 | P=142583 C=90725 | P >= C | PASS |
| M3 | Aggressive P90 > Conservative P90 (PO decision 11) | A=204450 C=96859 | A > C (strict) | PASS |
| M3 | Aggressive max highest of 3 (ties count) | C=98321 P=202928 A=220748 | A >= C and A >= P | PASS |
| M3 | Aggressive-role loss rate (indicted + bankrupt) <= 20% AND Aggressive-role mean of the bottom decile < Conservative-role mean of the bottom decile (PO decision 16) | loss 2.00%; bottom-decile mean A=59944 C=89724 | loss <= 20.00% and A bottom-decile mean < C bottom-decile mean | PASS |
| INFO | Aggressive P10 vs Conservative P10 (informational, not a verdict row; superseded M3 clause) | A P10=83337 C P10=90725 | informational | INFO |
| M3 | Frozen aggressive bot loss rate (indicted + bankrupt) | n/a (frozen aggressive not in run) | >= 10.00% | FAIL |
| M3 | Aggressive runs with >= 1 divestiture | 24.80% | >= 20.00% (no upper bound; PO decision 11) | PASS |
| M3 | Aggressive runs with >= 1 margin-call sale | 19.60% | >= 5.00% (PO decision 11) | PASS |
| M3 | Aggressive bankrupt rate | 0.00% | <= 10.00% | PASS |
| M4 | No main bot first on all of mean/median/P10/P90/max/survival (ties count; three main bots only, sentinels excluded: spec 9.4 wording ambiguous; PO decision 11) | conservative=1; BR:max_median=4; BR:max_p90=2 of 6 | no bot with 6 of 6 | PASS |
| M4 | Political and Aggressive roles each first on >= 1 of the 6 metrics (ties count; Conservative role exempt; PO decision 11) | conservative=surv_bp; BR:max_median=mean,median,p10,surv_bp; BR:max_p90=p90,max | political and aggressive roles >= 1 | PASS |
| M4 | BR:max_median top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt) | 56.40% | >= 5.00% | PASS |
| M4 | BR:max_p90 top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt) | 43.60% | >= 5.00% | PASS |
| M5 | sentinel_e median <= 1.10 x political-role (BR:max_median) median | 120868 vs 176130 (100x120868=12086800, 110x176130=19374300) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_f median <= 1.10 x political-role (BR:max_median) median | 131716 vs 176130 (100x131716=13171600, 110x176130=19374300) | 100*sentinel <= 110*political | PASS |
| M6 | C1 share at Q4 (always Predatory) | not run | abs(delta) <= 1.00 pp | FAIL |
| M6 | C1 share at Q8 (always Predatory) | not run | abs(delta) <= 1.00 pp | FAIL |
| M6 | C1 share at Q12 (always Predatory) | not run | abs(delta) <= 1.00 pp | FAIL |

## 10. Verdict

BR01: AMBER (AMB-1, AMB-3)
