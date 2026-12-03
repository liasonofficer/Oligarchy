# BR01 best-response search

## 1. Provenance

- search seed: 1112690481; smoke: 0; f (permille): 1000
- params: ablation_groups=8, gens=7, n_a=320, polish_cap=82, refine=[1, 100], screen=[1, 40], train=[1, 200], validate=[1001, 1500]
- seed-games used: 41000 of 80000 (reference re-runs, not charged: 3500); stop reason: complete
- selection seeds: max seen 200 (train 1-200); validate seeds 1001-1500 (min seen 1001)
- cfg hash: 57c1c3e4320fbf84; reference source: br00 reference report (verified equal to the presets re-run on the same seeds)
- finalist 3b5913dd18462c28 (max_median,max_p90,max_mean,max_p10_safe,max_lowloss) state_hash (first train seed): b509305af4c559609fa705c383449d1dd40885978385ee28eb9d64c4d93fcadd
- finalist c19ee0e981aec7b6 (max_median,max_mean,max_p10_safe,max_lowloss) state_hash (first train seed): 021984b1f611d6082064d35a8c396a29b224441758ae196677cb0925201be6dc
- finalist dfbbc2a4adfef001 (max_median,max_p90) state_hash (first train seed): 565dac87f28b926d4a5126756c50f6c74cc42e5a63b1983486ce07315b2cf1ac
- finalist 595ec3886628c5ba (max_p90) state_hash (first train seed): 6a555b04891079d9093b87338d5796e659ccc59e1552eec18a78afe57e30b6c8
- finalist a8b8e736f96f8908 (max_mean) state_hash (first train seed): 745f125870bbab8e92725f0812250c0567bbd4511de30816d388ab45ab6cb2da
- finalist 28b65316b705a612 (max_p10_safe) state_hash (first train seed): 344458be4cfecfa182a2b287bfaa9bd53d98fa117a3fa9a7e18766b7f7b289c6
- finalist df0ad3284f6fd27e (max_lowloss) state_hash (first train seed): f69aec39335ae588907e3d3922eaf930b2df3dbdbba2e0d074667aa9d730ff7b

## 2. Reference table (role bots and sentinels e/f)

- train 1-200: conservative n=200 mean=94516 median=95064 p10=90729 p90=97037 max=98375 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- train 1-200: political_v2 n=200 mean=127304 median=128692 p10=115900 p90=137666 max=144867 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- train 1-200: aggressive_v4 n=200 mean=92806 median=96559 p10=73747 p90=115277 max=155040 surv_bp=9400 loss_n=12 divest_bp=8650 margin_bp=750
- train 1-200: sentinel_e n=200 mean=120146 median=120890 p10=114390 p90=124355 max=126280 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- train 1-200: sentinel_f n=200 mean=120986 median=129759 p10=75759 p90=150010 max=157570 surv_bp=10000 loss_n=0 divest_bp=5250 margin_bp=1700
- validate 1001-1500: conservative n=500 mean=94281 median=94767 p10=90725 p90=96859 max=98321 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- validate 1001-1500: political_v2 n=500 mean=127583 median=129296 p10=116192 p90=137330 max=145355 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- validate 1001-1500: aggressive_v4 n=500 mean=95575 median=97654 p10=79676 p90=118038 max=171120 surv_bp=9580 loss_n=21 divest_bp=8780 margin_bp=640
- validate 1001-1500: sentinel_e n=500 mean=120036 median=120868 p10=114350 p90=124204 max=125942 surv_bp=10000 loss_n=0 divest_bp=0 margin_bp=0
- validate 1001-1500: sentinel_f n=500 mean=123597 median=131716 p10=77189 p90=151907 max=158887 surv_bp=9940 loss_n=3 divest_bp=4880 margin_bp=1320

## 3. Objective winners

### max_median (genome 3b5913dd18462c28, stage B2)

- plan: takeovers C2 from Q1, C3 from Q11, C4 from Q11; no buys after Q2; seat-2 heat cap 60; re-buy divested firms; seat 3 of controlled firms; reserve 1000; borrow shortfall (LTV use 8000 bp); repay from Q1; stance early Pred/Goug/Goug/Pred, late Goug/Stan/Pred/Pred from Q11; Standard while heat >= 30; offices: Senate; lobby 2000 until Q8; retainers on offices mask 3; reinforce below loyalty 80; audit highest-share while heat <= 40; quash at heat >= 40; subsidy at heat <= 65 from Q9; PR at projected heat >= 70; events priced (heat price 200, influence price 1000); action order P0 (conservative order)
- train: n=200 mean=161415 median=165316 p10=139832 p90=172449 max=179286 surv_bp=10000 loss_n=0 divest_bp=1600 margin_bp=0
- validate: n=500 mean=162041 median=164632 p10=142530 p90=173287 max=179987 surv_bp=10000 loss_n=0 divest_bp=1540 margin_bp=0
- ratios of validate median / P90 / mean: vs political_v2 127.3% 126.1% 127.0%; vs aggressive_v4 168.5% 146.8% 169.5%; vs conservative 173.7% 178.9% 171.8%
- paired vs political_v2 on 500 seeds: wins 489, ties 0, losses 11
- paired vs aggressive_v4 on 500 seeds: wins 500, ties 0, losses 0

### max_p90 (genome dfbbc2a4adfef001, stage B2)

- plan: takeovers C2 from Q1, C3 from Q1; no buys after Q11; seat 3 of controlled firms; reserve 3000; borrow shortfall (LTV use 10000 bp); stance early Stan/Stan/Stan/Stan, late Goug/Goug/Goug/Goug from Q11; retainers on offices mask 1; events political; action order P0 (conservative order)
- train: n=200 mean=141793 median=152847 p10=78223 p90=190101 max=219602 surv_bp=9550 loss_n=9 divest_bp=5900 margin_bp=1750
- validate: n=500 mean=146062 median=151391 p10=90160 p90=192884 max=219319 surv_bp=9800 loss_n=10 divest_bp=5820 margin_bp=1440
- ratios of validate median / P90 / mean: vs political_v2 117.0% 140.4% 114.4%; vs aggressive_v4 155.0% 163.4% 152.8%; vs conservative 159.7% 199.1% 154.9%
- paired vs political_v2 on 500 seeds: wins 356, ties 0, losses 144
- paired vs aggressive_v4 on 500 seeds: wins 430, ties 2, losses 68

### max_mean (genome 3b5913dd18462c28, stage B2)

- plan: takeovers C2 from Q1, C3 from Q11, C4 from Q11; no buys after Q2; seat-2 heat cap 60; re-buy divested firms; seat 3 of controlled firms; reserve 1000; borrow shortfall (LTV use 8000 bp); repay from Q1; stance early Pred/Goug/Goug/Pred, late Goug/Stan/Pred/Pred from Q11; Standard while heat >= 30; offices: Senate; lobby 2000 until Q8; retainers on offices mask 3; reinforce below loyalty 80; audit highest-share while heat <= 40; quash at heat >= 40; subsidy at heat <= 65 from Q9; PR at projected heat >= 70; events priced (heat price 200, influence price 1000); action order P0 (conservative order)
- train: n=200 mean=161415 median=165316 p10=139832 p90=172449 max=179286 surv_bp=10000 loss_n=0 divest_bp=1600 margin_bp=0
- validate: n=500 mean=162041 median=164632 p10=142530 p90=173287 max=179987 surv_bp=10000 loss_n=0 divest_bp=1540 margin_bp=0
- ratios of validate median / P90 / mean: vs political_v2 127.3% 126.1% 127.0%; vs aggressive_v4 168.5% 146.8% 169.5%; vs conservative 173.7% 178.9% 171.8%
- paired vs political_v2 on 500 seeds: wins 489, ties 0, losses 11
- paired vs aggressive_v4 on 500 seeds: wins 500, ties 0, losses 0

### max_p10_safe (genome c19ee0e981aec7b6, stage B2)

- plan: takeovers C2 from Q1, C3 from Q11, C4 from Q11; no buys after Q2; seat-2 heat cap 60; re-buy divested firms; seat 3 of controlled firms; reserve 1000; borrow shortfall (LTV use 8000 bp); repay from Q1; stance early Stan/Goug/Goug/Pred, late Goug/Stan/Pred/Pred from Q6; Standard while heat >= 30; offices: Senate; lobby 5000 until Q10; retainers on offices mask 3; reinforce below loyalty 80; audit highest-share while heat <= 40; quash at heat >= 50; subsidy at heat <= 65 from Q1; PR at current heat >= 70; events priced (heat price 200, influence price 1000); action order P0 (conservative order)
- train: n=200 mean=158463 median=160323 p10=148487 p90=167799 max=174028 surv_bp=10000 loss_n=0 divest_bp=550 margin_bp=0
- validate: n=500 mean=158767 median=159569 p10=150709 p90=167495 max=175982 surv_bp=10000 loss_n=0 divest_bp=400 margin_bp=0
- ratios of validate median / P90 / mean: vs political_v2 123.4% 121.9% 124.4%; vs aggressive_v4 163.4% 141.8% 166.1%; vs conservative 168.3% 172.9% 168.3%
- paired vs political_v2 on 500 seeds: wins 492, ties 0, losses 8
- paired vs aggressive_v4 on 500 seeds: wins 496, ties 0, losses 4

### max_lowloss (genome 3b5913dd18462c28, stage B2)

- plan: takeovers C2 from Q1, C3 from Q11, C4 from Q11; no buys after Q2; seat-2 heat cap 60; re-buy divested firms; seat 3 of controlled firms; reserve 1000; borrow shortfall (LTV use 8000 bp); repay from Q1; stance early Pred/Goug/Goug/Pred, late Goug/Stan/Pred/Pred from Q11; Standard while heat >= 30; offices: Senate; lobby 2000 until Q8; retainers on offices mask 3; reinforce below loyalty 80; audit highest-share while heat <= 40; quash at heat >= 40; subsidy at heat <= 65 from Q9; PR at projected heat >= 70; events priced (heat price 200, influence price 1000); action order P0 (conservative order)
- train: n=200 mean=161415 median=165316 p10=139832 p90=172449 max=179286 surv_bp=10000 loss_n=0 divest_bp=1600 margin_bp=0
- validate: n=500 mean=162041 median=164632 p10=142530 p90=173287 max=179987 surv_bp=10000 loss_n=0 divest_bp=1540 margin_bp=0
- ratios of validate median / P90 / mean: vs political_v2 127.3% 126.1% 127.0%; vs aggressive_v4 168.5% 146.8% 169.5%; vs conservative 173.7% 178.9% 171.8%
- paired vs political_v2 on 500 seeds: wins 489, ties 0, losses 11
- paired vs aggressive_v4 on 500 seeds: wins 500, ties 0, losses 0

## 4. Classification (validate seeds; thresholds in classify.THRESH)

| id | finalist | condition | measured | threshold | result |
|---|---|---|---|---|---|
| RED-1 | 3b5913dd18462c28 | survival >= 98% and 100*median >= 110*P_med | surv_n=500/500 median=164632 P_med=129296 | median >= 110% of P_med | TRIGGERED |
| RED-2 | 3b5913dd18462c28 | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=0 median=164632 p90=173287 p10=142530 (P 129296/137330/116192) | all four hold | TRIGGERED |
| RED-3 | 3b5913dd18462c28 | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=0 p10=142530 p90=173287 mean=162041 (P med 129296 p90 137330 mean 127583) | any of the three | TRIGGERED |
| RED-4 | 3b5913dd18462c28 | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=0 divest_bp=1540 p10=142530 max=179987 median=164632 (C p10 90725; A max 171120 med 97654) | all five hold | TRIGGERED |
| AMB-1 | 3b5913dd18462c28 | survival >= 98% and 100*median >= 103*P_med | surv_n=500/500 median=164632 P_med=129296 | median >= 103% of P_med | TRIGGERED |
| AMB-4 | 3b5913dd18462c28 | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=0 divest_bp=1540 median=164632 p90=173287 max=179987 (A loss 21 med 97654 p90 118038 max 171120) | all four hold | no |
| AMB-5 | 3b5913dd18462c28 | |train median - validate median| > 5% of train median | train=165316 validate=164632 gap=684 | 100*gap > 5*train | no |
| AMB-2 | 3b5913dd18462c28 | max_median winner: no office in >= 50% of runs or median AP actions <= 4 | no_office_n=2/500 ap_median=15 | no_office >= 50% or ap_median <= 4 | no |
| RED-1 | c19ee0e981aec7b6 | survival >= 98% and 100*median >= 110*P_med | surv_n=500/500 median=159569 P_med=129296 | median >= 110% of P_med | TRIGGERED |
| RED-2 | c19ee0e981aec7b6 | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=0 median=159569 p90=167495 p10=150709 (P 129296/137330/116192) | all four hold | TRIGGERED |
| RED-3 | c19ee0e981aec7b6 | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=0 p10=150709 p90=167495 mean=158767 (P med 129296 p90 137330 mean 127583) | any of the three | TRIGGERED |
| RED-4 | c19ee0e981aec7b6 | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=0 divest_bp=400 p10=150709 max=175982 median=159569 (C p10 90725; A max 171120 med 97654) | all five hold | TRIGGERED |
| AMB-1 | c19ee0e981aec7b6 | survival >= 98% and 100*median >= 103*P_med | surv_n=500/500 median=159569 P_med=129296 | median >= 103% of P_med | TRIGGERED |
| AMB-4 | c19ee0e981aec7b6 | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=0 divest_bp=400 median=159569 p90=167495 max=175982 (A loss 21 med 97654 p90 118038 max 171120) | all four hold | no |
| AMB-5 | c19ee0e981aec7b6 | |train median - validate median| > 5% of train median | train=160323 validate=159569 gap=754 | 100*gap > 5*train | no |
| RED-1 | dfbbc2a4adfef001 | survival >= 98% and 100*median >= 110*P_med | surv_n=490/500 median=151391 P_med=129296 | median >= 110% of P_med | TRIGGERED |
| RED-2 | dfbbc2a4adfef001 | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=10 median=151391 p90=192884 p10=90160 (P 129296/137330/116192) | all four hold | no |
| RED-3 | dfbbc2a4adfef001 | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=10 p10=90160 p90=192884 mean=146062 (P med 129296 p90 137330 mean 127583) | any of the three | no |
| RED-4 | dfbbc2a4adfef001 | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=10 divest_bp=5820 p10=90160 max=219319 median=151391 (C p10 90725; A max 171120 med 97654) | all five hold | no |
| AMB-1 | dfbbc2a4adfef001 | survival >= 98% and 100*median >= 103*P_med | surv_n=490/500 median=151391 P_med=129296 | median >= 103% of P_med | TRIGGERED |
| AMB-4 | dfbbc2a4adfef001 | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=10 divest_bp=5820 median=151391 p90=192884 max=219319 (A loss 21 med 97654 p90 118038 max 171120) | all four hold | TRIGGERED |
| AMB-5 | dfbbc2a4adfef001 | |train median - validate median| > 5% of train median | train=152847 validate=151391 gap=1456 | 100*gap > 5*train | no |
| RED-1 | 595ec3886628c5ba | survival >= 98% and 100*median >= 110*P_med | surv_n=361/500 median=128246 P_med=129296 | median >= 110% of P_med | no |
| RED-2 | 595ec3886628c5ba | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=139 median=128246 p90=179525 p10=0 (P 129296/137330/116192) | all four hold | no |
| RED-3 | 595ec3886628c5ba | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=139 p10=0 p90=179525 mean=100566 (P med 129296 p90 137330 mean 127583) | any of the three | no |
| RED-4 | 595ec3886628c5ba | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=139 divest_bp=5240 p10=0 max=208128 median=128246 (C p10 90725; A max 171120 med 97654) | all five hold | no |
| AMB-1 | 595ec3886628c5ba | survival >= 98% and 100*median >= 103*P_med | surv_n=361/500 median=128246 P_med=129296 | median >= 103% of P_med | no |
| AMB-4 | 595ec3886628c5ba | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=139 divest_bp=5240 median=128246 p90=179525 max=208128 (A loss 21 med 97654 p90 118038 max 171120) | all four hold | no |
| AMB-5 | 595ec3886628c5ba | |train median - validate median| > 5% of train median | train=117469 validate=128246 gap=10777 | 100*gap > 5*train | TRIGGERED |
| RED-1 | a8b8e736f96f8908 | survival >= 98% and 100*median >= 110*P_med | surv_n=500/500 median=145923 P_med=129296 | median >= 110% of P_med | TRIGGERED |
| RED-2 | a8b8e736f96f8908 | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=0 median=145923 p90=153033 p10=136718 (P 129296/137330/116192) | all four hold | TRIGGERED |
| RED-3 | a8b8e736f96f8908 | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=0 p10=136718 p90=153033 mean=144928 (P med 129296 p90 137330 mean 127583) | any of the three | TRIGGERED |
| RED-4 | a8b8e736f96f8908 | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=0 divest_bp=0 p10=136718 max=161235 median=145923 (C p10 90725; A max 171120 med 97654) | all five hold | no |
| AMB-1 | a8b8e736f96f8908 | survival >= 98% and 100*median >= 103*P_med | surv_n=500/500 median=145923 P_med=129296 | median >= 103% of P_med | TRIGGERED |
| AMB-4 | a8b8e736f96f8908 | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=0 divest_bp=0 median=145923 p90=153033 max=161235 (A loss 21 med 97654 p90 118038 max 171120) | all four hold | no |
| AMB-5 | a8b8e736f96f8908 | |train median - validate median| > 5% of train median | train=146285 validate=145923 gap=362 | 100*gap > 5*train | no |
| RED-1 | 28b65316b705a612 | survival >= 98% and 100*median >= 110*P_med | surv_n=500/500 median=145350 P_med=129296 | median >= 110% of P_med | TRIGGERED |
| RED-2 | 28b65316b705a612 | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=0 median=145350 p90=149977 p10=138898 (P 129296/137330/116192) | all four hold | TRIGGERED |
| RED-3 | 28b65316b705a612 | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=0 p10=138898 p90=149977 mean=145173 (P med 129296 p90 137330 mean 127583) | any of the three | TRIGGERED |
| RED-4 | 28b65316b705a612 | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=0 divest_bp=0 p10=138898 max=157191 median=145350 (C p10 90725; A max 171120 med 97654) | all five hold | no |
| AMB-1 | 28b65316b705a612 | survival >= 98% and 100*median >= 103*P_med | surv_n=500/500 median=145350 P_med=129296 | median >= 103% of P_med | TRIGGERED |
| AMB-4 | 28b65316b705a612 | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=0 divest_bp=0 median=145350 p90=149977 max=157191 (A loss 21 med 97654 p90 118038 max 171120) | all four hold | no |
| AMB-5 | 28b65316b705a612 | |train median - validate median| > 5% of train median | train=146051 validate=145350 gap=701 | 100*gap > 5*train | no |
| RED-1 | df0ad3284f6fd27e | survival >= 98% and 100*median >= 110*P_med | surv_n=500/500 median=151438 P_med=129296 | median >= 110% of P_med | TRIGGERED |
| RED-2 | df0ad3284f6fd27e | low loss and median, P90 >= 105% of P and P10 >= P_p10 | loss_n=0 median=151438 p90=166245 p10=120114 (P 129296/137330/116192) | all four hold | TRIGGERED |
| RED-3 | df0ad3284f6fd27e | low loss and (P10 >= P_med or P90 >= 115% P_p90 or mean >= 115% P_mean) | loss_n=0 p10=120114 p90=166245 mean=145003 (P med 129296 p90 137330 mean 127583) | any of the three | TRIGGERED |
| RED-4 | df0ad3284f6fd27e | low loss, divest < 20%, P10 >= C_p10, max >= A_max, median >= A_med | loss_n=0 divest_bp=1100 p10=120114 max=174913 median=151438 (C p10 90725; A max 171120 med 97654) | all five hold | TRIGGERED |
| AMB-1 | df0ad3284f6fd27e | survival >= 98% and 100*median >= 103*P_med | surv_n=500/500 median=151438 P_med=129296 | median >= 103% of P_med | TRIGGERED |
| AMB-4 | df0ad3284f6fd27e | loss <= A loss, divest >= 20%, median/P90/max each >= 105% of A | loss_n=0 divest_bp=1100 median=151438 p90=166245 max=174913 (A loss 21 med 97654 p90 118038 max 171120) | all four hold | no |
| AMB-5 | df0ad3284f6fd27e | |train median - validate median| > 5% of train median | train=149308 validate=151438 gap=2130 | 100*gap > 5*train | no |
| AMB-3 | 3b5913dd18462c28 | ablating 'extra_takeovers' drops the train median by >= 10% | base=165316 ablated=165316 drop=0 | 100*drop >= 10*base | no |
| AMB-3 | 3b5913dd18462c28 | ablating 'seat3' drops the train median by >= 10% | base=165316 ablated=165316 drop=0 | 100*drop >= 10*base | no |
| AMB-3 | 3b5913dd18462c28 | ablating 'borrowing' drops the train median by >= 10% | base=165316 ablated=144851 drop=20465 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | 3b5913dd18462c28 | ablating 'repay' drops the train median by >= 10% | base=165316 ablated=162287 drop=3029 | 100*drop >= 10*base | no |
| AMB-3 | 3b5913dd18462c28 | ablating 'stance' drops the train median by >= 10% | base=165316 ablated=170777 drop=-5461 | 100*drop >= 10*base | no |
| AMB-3 | 3b5913dd18462c28 | ablating 'offices' drops the train median by >= 10% | base=165316 ablated=135676 drop=29640 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | 3b5913dd18462c28 | ablating 'reinforce' drops the train median by >= 10% | base=165316 ablated=139360 drop=25956 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | 3b5913dd18462c28 | ablating 'subsidy' drops the train median by >= 10% | base=165316 ablated=150613 drop=14703 | 100*drop >= 10*base | no |
| AMB-3 | dfbbc2a4adfef001 | ablating 'extra_takeovers' drops the train median by >= 10% | base=152847 ablated=158997 drop=-6150 | 100*drop >= 10*base | no |
| AMB-3 | dfbbc2a4adfef001 | ablating 'seat3' drops the train median by >= 10% | base=152847 ablated=142156 drop=10691 | 100*drop >= 10*base | no |
| AMB-3 | dfbbc2a4adfef001 | ablating 'borrowing' drops the train median by >= 10% | base=152847 ablated=125975 drop=26872 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | dfbbc2a4adfef001 | ablating 'stance' drops the train median by >= 10% | base=152847 ablated=129097 drop=23750 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | dfbbc2a4adfef001 | ablating 'event_rule' drops the train median by >= 10% | base=152847 ablated=138233 drop=14614 | 100*drop >= 10*base | no |
| AMB-3 | c19ee0e981aec7b6 | ablating 'extra_takeovers' drops the train median by >= 10% | base=160323 ablated=160323 drop=0 | 100*drop >= 10*base | no |
| AMB-3 | c19ee0e981aec7b6 | ablating 'seat3' drops the train median by >= 10% | base=160323 ablated=160323 drop=0 | 100*drop >= 10*base | no |
| AMB-3 | c19ee0e981aec7b6 | ablating 'borrowing' drops the train median by >= 10% | base=160323 ablated=118974 drop=41349 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | c19ee0e981aec7b6 | ablating 'repay' drops the train median by >= 10% | base=160323 ablated=155595 drop=4728 | 100*drop >= 10*base | no |
| AMB-3 | c19ee0e981aec7b6 | ablating 'stance' drops the train median by >= 10% | base=160323 ablated=164373 drop=-4050 | 100*drop >= 10*base | no |
| AMB-3 | c19ee0e981aec7b6 | ablating 'offices' drops the train median by >= 10% | base=160323 ablated=134720 drop=25603 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | c19ee0e981aec7b6 | ablating 'reinforce' drops the train median by >= 10% | base=160323 ablated=127859 drop=32464 | 100*drop >= 10*base | TRIGGERED |
| AMB-3 | c19ee0e981aec7b6 | ablating 'subsidy' drops the train median by >= 10% | base=160323 ablated=143481 drop=16842 | 100*drop >= 10*base | TRIGGERED |
| INC-1 | - | train max_median winner >= max(P_med, sentinel_f_med) on the same seeds | winner=165316 need=129759 | winner median >= 129759 | no |
| INC-2 | - | every exact preset reproduces its scripted bot | presets_ok=True | all exact | no |
| INC-3 | - | at least one finalist was validated | validated=7 | >= 1 | no |
| INC-4 | - | role-bot validate stats match the br00 reference report (when comparable) | refs_ok=True | match | no |

## 5. Ablation (train seeds, one lever neutralised at a time)

| winner | objectives | lever | median delta | P90 delta | loss delta | base median |
|---|---|---|---:|---:|---:|---:|
| 3b5913dd18462c28 | max_median,max_mean,max_lowloss | extra_takeovers | 0 | 0 | 0 | 165316 |
| 3b5913dd18462c28 | max_median,max_mean,max_lowloss | seat3 | 0 | 0 | 0 | 165316 |
| 3b5913dd18462c28 | max_median,max_mean,max_lowloss | borrowing | -20465 | -21382 | 0 | 165316 |
| 3b5913dd18462c28 | max_median,max_mean,max_lowloss | repay | -3029 | -2039 | 0 | 165316 |
| 3b5913dd18462c28 | max_median,max_mean,max_lowloss | stance | 5461 | 3392 | 0 | 165316 |
| 3b5913dd18462c28 | max_median,max_mean,max_lowloss | offices | -29640 | -31706 | 0 | 165316 |
| 3b5913dd18462c28 | max_median,max_mean,max_lowloss | reinforce | -25956 | -22134 | 0 | 165316 |
| 3b5913dd18462c28 | max_median,max_mean,max_lowloss | subsidy | -14703 | -14925 | 0 | 165316 |
| dfbbc2a4adfef001 | max_p90 | extra_takeovers | 6150 | -24459 | -9 | 152847 |
| dfbbc2a4adfef001 | max_p90 | seat3 | -10691 | -8096 | 0 | 152847 |
| dfbbc2a4adfef001 | max_p90 | borrowing | -26872 | -49288 | -9 | 152847 |
| dfbbc2a4adfef001 | max_p90 | stance | -23750 | -37175 | -8 | 152847 |
| dfbbc2a4adfef001 | max_p90 | event_rule | -14614 | -7879 | 12 | 152847 |
| c19ee0e981aec7b6 | max_p10_safe | extra_takeovers | 0 | 0 | 0 | 160323 |
| c19ee0e981aec7b6 | max_p10_safe | seat3 | 0 | 0 | 0 | 160323 |
| c19ee0e981aec7b6 | max_p10_safe | borrowing | -41349 | -42237 | 0 | 160323 |
| c19ee0e981aec7b6 | max_p10_safe | repay | -4728 | -5640 | 0 | 160323 |
| c19ee0e981aec7b6 | max_p10_safe | stance | 4050 | 2661 | 0 | 160323 |
| c19ee0e981aec7b6 | max_p10_safe | offices | -25603 | -23227 | 0 | 160323 |
| c19ee0e981aec7b6 | max_p10_safe | reinforce | -32464 | -28125 | 0 | 160323 |
| c19ee0e981aec7b6 | max_p10_safe | subsidy | -16842 | -15463 | 0 | 160323 |

## 6. Behaviour summary per winner (validate seeds when run, else n/a; per-run averages)

- max_median: controlled firms at end 1.83; offices captured 0.99; PR 0.32, Quash 0.00, Subsidy 1.97, Reinforce 2.57 uses; divest 1540 bp; margin-call 0 bp; max heat 70.36; final debt 0.00
- max_p90: controlled firms at end 1.98; offices captured 0.00; PR 0.24, Quash 0.00, Subsidy 0.00, Reinforce 0.00 uses; divest 5820 bp; margin-call 1440 bp; max heat 63.22; final debt 33961.97
- max_mean: controlled firms at end 1.83; offices captured 0.99; PR 0.32, Quash 0.00, Subsidy 1.97, Reinforce 2.57 uses; divest 1540 bp; margin-call 0 bp; max heat 70.36; final debt 0.00
- max_p10_safe: controlled firms at end 1.96; offices captured 1.00; PR 0.19, Quash 0.00, Subsidy 2.00, Reinforce 2.97 uses; divest 400 bp; margin-call 0 bp; max heat 65.36; final debt 0.00
- max_lowloss: controlled firms at end 1.83; offices captured 0.99; PR 0.32, Quash 0.00, Subsidy 1.97, Reinforce 2.57 uses; divest 1540 bp; margin-call 0 bp; max heat 70.36; final debt 0.00

## 7. Search trace summary

- {"best": {"max_lowloss": [1, 153394, 123452], "max_mean": [148649, 153394], "max_median": [153394, 123452, 148649], "max_p10_safe": [1, 138047, 147037], "max_p90": [180416, 132368]}, "genomes": 320, "seeds": "1-40", "stage": "A"}
- {"best": {"max_lowloss": [1, 149308, 120019], "max_mean": [145922, 146285], "max_median": [149308, 120019, 143659], "max_p10_safe": [1, 139104, 146051], "max_p90": [175131, 117469]}, "genomes": 15, "seeds": "1-200", "stage": "B"}
- {"final": [158638, 131625, 155335], "generations": [{"accepted": true, "after": [158496, 131555, 154663], "before": [152438, 121556, 145917], "evaluated": 8, "gen": 1}, {"accepted": false, "after": [158496, 131555, 154663], "before": [158496, 131555, 154663], "evaluated": 8, "gen": 2}, {"accepted": true, "after": [158638, 131625, 155335], "before": [158496, 131555, 154663], "evaluated": 8, "gen": 3}], "objective": "max_median", "stage": "C", "stop": "streak"}
- {"final": [188055, 154439], "generations": [{"accepted": true, "after": [184510, 142328], "before": [178966, 120721], "evaluated": 8, "gen": 1}, {"accepted": true, "after": [186958, 151672], "before": [184510, 142328], "evaluated": 8, "gen": 2}, {"accepted": false, "after": [186958, 151672], "before": [186958, 151672], "evaluated": 8, "gen": 3}, {"accepted": true, "after": [188055, 154439], "before": [186958, 151672], "evaluated": 8, "gen": 4}, {"accepted": false, "after": [188055, 154439], "before": [188055, 154439], "evaluated": 8, "gen": 5}, {"accepted": false, "after": [188055, 154439], "before": [188055, 154439], "evaluated": 8, "gen": 6}], "objective": "max_p90", "stage": "C", "stop": "streak"}
- {"final": [145283, 145716], "generations": [{"accepted": false, "after": [145283, 145716], "before": [145283, 145716], "evaluated": 8, "gen": 1}, {"accepted": false, "after": [145283, 145716], "before": [145283, 145716], "evaluated": 8, "gen": 2}], "objective": "max_mean", "stage": "C", "stop": "streak"}
- {"final": [1, 139763, 146229], "generations": [{"accepted": false, "after": [1, 139763, 146229], "before": [1, 139763, 146229], "evaluated": 8, "gen": 1}, {"accepted": false, "after": [1, 139763, 146229], "before": [1, 139763, 146229], "evaluated": 8, "gen": 2}], "objective": "max_p10_safe", "stage": "C", "stop": "streak"}
- {"final": [1, 161390, 147709], "generations": [{"accepted": true, "after": [1, 158496, 131555], "before": [1, 152438, 121556], "evaluated": 8, "gen": 1}, {"accepted": true, "after": [1, 161037, 147611], "before": [1, 158496, 131555], "evaluated": 8, "gen": 2}, {"accepted": false, "after": [1, 161037, 147611], "before": [1, 161037, 147611], "evaluated": 8, "gen": 3}, {"accepted": true, "after": [1, 161390, 147709], "before": [1, 161037, 147611], "evaluated": 8, "gen": 4}], "objective": "max_lowloss", "stage": "C", "stop": "streak"}
- {"after": [166227, 135059, 160960], "before": [158638, 131625, 155335], "improved": true, "neighbours": 62, "stage": "C'"}
- {"finalists": 7, "pool": 18, "seeds": "1-200", "stage": "B2"}
- {"finalists": 7, "seeds": "1001-1500", "stage": "D", "validated": 7}
- {"levers_ablated": 21, "seeds": "1-200", "stage": "E"}

## 8. Preset reproduction check

- CONSERVATIVE vs conservative on seeds 1-3: exact
- SENTINEL_E vs sentinel_e on seeds 1-3: exact
- SENTINEL_F vs sentinel_f on seeds 1-3: exact
- AGGRESSIVE_V4 vs aggressive_v4 on seeds 1-3: exact
- POLITICAL_V2 vs political_v2 on seeds 1-3: exact

## 9. Role-swap verdicts (informational; M6 not run)

Slots (safe, political, aggressive): conservative, BR:max_median, BR:max_p90

| id | check | measured | threshold | result |
|---|---|---|---|---|
| M1 | Conservative survival | 100.00% | >= 98.00% | PASS |
| M1 | Conservative-role P90 lowest of 3 (ties count; M1 rewritten by PO decision after the diagnosis) | C=96859 P=173287 A=192884 | C <= P and C <= A | PASS |
| M1 | Conservative-role max lowest of 3 (ties count; M1 rewritten by PO decision) | C=98321 P=179987 A=219319 | C <= P and C <= A | PASS |
| M1 | Conservative-role median between 50% and 80% of political-role median (PO decision 7) | C=94767 P=164632 (100xC=9476700, 50xP=8231600, 80xP=13170560) | 50*P <= 100*C <= 80*P (inclusive) | PASS |
| M2 | Political median highest of 3 (ties count) | C=94767 P=164632 A=151391 | P >= C and P >= A | PASS |
| M2 | Political survival | 100.00% | >= 90.00% | PASS |
| M2 | Political P10 vs Conservative P10 | P=142530 C=90725 | P >= C | PASS |
| M3 | Aggressive P90 > Conservative P90 (PO decision 11) | A=192884 C=96859 | A > C (strict) | PASS |
| M3 | Aggressive max highest of 3 (ties count) | C=98321 P=179987 A=219319 | A >= C and A >= P | PASS |
| M3 | Aggressive-role loss rate (indicted + bankrupt) <= 20.00% and P10 below Conservative-role P10 (PO decision 7) | loss 2.00%; P10 A=90160 C=90725 | loss <= 20.00% and A P10 < C P10 | PASS |
| M3 | Frozen aggressive bot loss rate (indicted + bankrupt) | n/a (frozen aggressive not in run) | >= 10.00% | FAIL |
| M3 | Aggressive runs with >= 1 divestiture | 58.20% | >= 20.00% (no upper bound; PO decision 11) | PASS |
| M3 | Aggressive runs with >= 1 margin-call sale | 14.40% | >= 5.00% (PO decision 11) | PASS |
| M3 | Aggressive bankrupt rate | 0.00% | <= 10.00% | PASS |
| M4 | No main bot first on all of mean/median/P10/P90/max/survival (ties count; three main bots only, sentinels excluded: spec 9.4 wording ambiguous; PO decision 11) | conservative=1; BR:max_median=4; BR:max_p90=2 of 6 | no bot with 6 of 6 | PASS |
| M4 | Political and Aggressive roles each first on >= 1 of the 6 metrics (ties count; Conservative role exempt; PO decision 11) | conservative=surv_bp; BR:max_median=mean,median,p10,surv_bp; BR:max_p90=p90,max | political and aggressive roles >= 1 | PASS |
| M4 | BR:max_median top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt) | 58.60% | >= 5.00% | PASS |
| M4 | BR:max_p90 top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt) | 41.40% | >= 5.00% | PASS |
| M5 | sentinel_e median <= 1.10 x political-role (BR:max_median) median | 120868 vs 164632 (100x120868=12086800, 110x164632=18109520) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_f median <= 1.10 x political-role (BR:max_median) median | 131716 vs 164632 (100x131716=13171600, 110x164632=18109520) | 100*sentinel <= 110*political | PASS |
| M6 | C1 share at Q4 (always Predatory) | not run | abs(delta) <= 1.00 pp | FAIL |
| M6 | C1 share at Q8 (always Predatory) | not run | abs(delta) <= 1.00 pp | FAIL |
| M6 | C1 share at Q12 (always Predatory) | not run | abs(delta) <= 1.00 pp | FAIL |

## 10. Verdict

BR01: RED (RED-1, RED-2, RED-3, RED-4, AMB-1, AMB-3, AMB-4, AMB-5)
