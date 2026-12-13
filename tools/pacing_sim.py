"""
Pacing simulator for Run a Fishing Harbor (Phase 0 of the slow-progression plan).

Models a greedy, continuously-active manual player and prints the time (hours)
at which each shop item / upgrade becomes affordable AND unlocked, for the OLD
rules and the NEW rules, so prices/gates can be tuned with data.

Usage:  python tools/pacing_sim.py            (prints OLD vs NEW report)
        python tools/pacing_sim.py --json     (machine-readable)
Keep the numbers in NEW in sync with src/shared/Config/Progression.luau etc.
"""
from __future__ import annotations
import math, json, sys, copy

RARITIES = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
TIER_INDEX = {r: i for i, r in enumerate(RARITIES)}
XP_BY_RARITY = {"Common": 10, "Uncommon": 20, "Rare": 40, "Epic": 80, "Legendary": 180}

# average base value per rarity per zone (from Fish.luau; Mythic ignored: 1e-6 outside Mythic Zone)
AVG_VALUE = {
    "ShallowDock": {"Common": 11.0, "Uncommon": 23.0, "Rare": 52.0, "Epic": 120.0, "Legendary": 300.0},
    "CoralBay": {"Common": 29.0, "Uncommon": 62.0, "Rare": 135.0, "Epic": 310.0, "Legendary": 750.0},
}

ROD_ORDER = ["StarterRod", "TealSpinner", "CoralStriker", "CaptainRod", "GoldenBrickRod"]
ROD_BASE = {  # luck, biteMin, biteMax
    "StarterRod": (1.0, 2.0, 4.0), "TealSpinner": (1.25, 1.7, 3.4), "CoralStriker": (1.55, 1.5, 3.0),
    "CaptainRod": (1.95, 1.2, 2.5), "GoldenBrickRod": (2.5, 1.0, 2.1),
}
UPG = [  # level: luckBonus, biteMult, mutMult, pearlBonus, costMult, pearlCost
    (0.00, 1.00, 1.00, 0.00, 0.0, 0), (0.15, 0.92, 1.15, 0.02, 1.0, 0), (0.35, 0.84, 1.35, 0.05, 2.2, 0),
    (0.60, 0.76, 1.65, 0.09, 4.5, 1), (0.95, 0.68, 2.05, 0.14, 8.5, 2),
]
AUTO_BY_ROD = {"StarterRod": 8.0, "TealSpinner": 7.0, "CoralStriker": 6.0, "CaptainRod": 5.0, "GoldenBrickRod": 4.0}
STALL = [(5.0, 5), (3.8, 10), (2.8, 15), (2.0, 25)]  # interval, stock
BUCKET = [10, 20, 40]
BAG = [5, 12, 25, 50, 100]
MUT_EV_BASE = 0.13  # expected extra multiplier fraction from mutations at x1.0 chance scale


def old_cfg():
    return dict(
        name="OLD",
        rar_w={"Common": 580, "Uncommon": 250, "Rare": 110, "Epic": 44, "Legendary": 13}, slope=0.45,
        pearl={"Rare": 0.025, "Epic": 0.10, "Legendary": 0.50},
        bite_scale=1.0, bite_floor=(0.45, 0.95), cooldown=0.4,
        taps={"Common": 1, "Uncommon": 2, "Rare": 3, "Epic": 5, "Legendary": 7},
        auto_scale=1.0, net_scale=1.0, auto_floor=1.2,
        xp_need=lambda l: 60 + (l - 1) * 45, xp_src={"Rod": 1.0, "AutoRod": 1.0, "Net": 1.0},
        rod_price={"TealSpinner": 120, "CoralStriker": 420, "CaptainRod": 1250, "GoldenBrickRod": 3600},
        upg_coef=0.45, max_level=999,
        bag_price=[0, 120, 650, 2600, 9500], bag_gate=[1, 1, 1, 1, 1],
        boat=[("Rowboat", 4500, 2, 1), ("Motorboat", 18000, 5, 1), ("Trawler", 65000, 12, 1)],
        net_price=[("SmallPierNet", 220, 12, 1, 1), ("HarborTrawlNet", 950, 10, 2, 1)],
        spots=[(450, 1), (1800, 1), (6500, 1)], swap_price={"TealSpinner": 300, "CoralStriker": 850, "CaptainRod": 2200, "GoldenBrickRod": 5500},
        bucket=[(900, 1), (3200, 1)], stall=[(550, 1), (1800, 1), (5500, 1)], aq=[(800, 1), (2800, 1), (8500, 1)],
        rod_gate={r: 1 for r in ROD_ORDER}, upg_gate={2: 1, 3: 1, 4: 1, 5: 1},
        net_gate=[1, 1], index_req_trawler=12, bad_luck=False,
    )


def new_cfg():
    c = old_cfg()
    c.update(
        name="NEW",
        rar_w={"Common": 640, "Uncommon": 255, "Rare": 75, "Epic": 20, "Legendary": 13}, slope=0.30,
        pearl={"Rare": 0.035, "Epic": 0.15, "Legendary": 0.50},
        bite_scale=1.75, bite_floor=(0.8, 1.7), cooldown=1.5,
        taps={"Common": 2, "Uncommon": 3, "Rare": 4, "Epic": 7, "Legendary": 10},
        auto_scale=1.45, net_scale=1.35, auto_floor=2.0,
        xp_need=lambda l: int(math.floor((50 + 50 * l ** 1.55 + 4.8 * l ** 2.55) / 5 + 0.5) * 5),
        xp_src={"Rod": 1.0, "AutoRod": 0.20, "Net": 0.12}, max_level=65,
        rod_price={"TealSpinner": 300, "CoralStriker": 1400, "CaptainRod": 7500, "GoldenBrickRod": 45000},
        upg_coef=0.35,
        bag_price=[0, 200, 2200, 12000, 90000], bag_gate=[1, 2, 6, 14, 24],
        boat=[("Rowboat", 14000, 3, 10), ("Motorboat", 150000, 8, 20), ("Trawler", 750000, 15, 32)],
        net_price=[("SmallPierNet", 700, 18, 1, 4), ("HarborTrawlNet", 3800, 15, 2, 12)],
        spots=[(800, 3), (5000, 12), (24000, 22)],
        swap_price={"TealSpinner": 900, "CoralStriker": 3000, "CaptainRod": 10000, "GoldenBrickRod": 40000},
        bucket=[(2500, 7), (12000, 16)], stall=[(1800, 5), (7500, 12), (45000, 22)], aq=[(2500, 8), (11000, 17), (80000, 27)],
        rod_gate={"StarterRod": 1, "TealSpinner": 3, "CoralStriker": 8, "CaptainRod": 15, "GoldenBrickRod": 25},
        upg_gate={2: 5, 3: 12, 4: 20, 5: 30}, index_req_trawler=15, bad_luck=True,
    )
    return c


def rarity_probs(cfg, luck):
    luck = min(max(luck, 1.0), 4.5)
    w = {r: cfg["rar_w"][r] * (1 + (luck - 1) * TIER_INDEX[r] * cfg["slope"]) for r in RARITIES}
    t = sum(w.values())
    return {r: w[r] / t for r in RARITIES}


class Sim:
    def __init__(self, cfg, hours=40.0, tap_rate=4.0):
        self.c, self.hours, self.tap = cfg, hours, tap_rate
        self.t = 0.0
        self.cash, self.pearls, self.level, self.xp = 100.0, 0, 1, 0.0
        self.rods = {"StarterRod": 1}
        self.eq = "StarterRod"
        self.bag, self.boat, self.nets = 0, 0, []
        self.spots, self.spot_rod = 0, []
        self.bucket, self.stall, self.aq = 0, 0, 0
        self.events = {}
        self.indexed = 0.0
        self.dry = 0
        self.gates = {}
        self.level_t = {1: 0.0}

    # ---- derived stats
    def luck(self):
        base, _, _ = ROD_BASE[self.eq]
        l = base + UPG[self.rods[self.eq] - 1][0]
        if self.boat > 0:
            l += 0.35  # Coral Bay base luck bonus
        return l

    def zone(self):
        return "CoralBay" if self.boat > 0 else "ShallowDock"

    def cycle(self):
        c = self.c
        base, bmin, bmax = ROD_BASE[self.eq]
        u = UPG[self.rods[self.eq] - 1]
        lo = max(c["bite_floor"][0], bmin * u[1] * c["bite_scale"])
        hi = max(c["bite_floor"][1], bmax * u[1] * c["bite_scale"])
        bite = (lo + hi) / 2
        probs = rarity_probs(c, self.luck())
        rod_power = ROD_ORDER.index(self.eq) + 1 + (self.rods[self.eq] - 1) * 0.45
        tap_power = 1 + (rod_power - 1) * 0.14
        reel = sum(probs[r] * max(1, math.ceil(c["taps"][r] / tap_power)) for r in RARITIES) / self.tap
        return bite + reel + 0.8 + 0.7 + c["cooldown"], probs

    def fish_value(self, probs, rod_id=None, luck=None):
        z = self.zone()
        mut = 1 + MUT_EV_BASE * UPG[(self.rods[self.eq] if rod_id is None else 1) - 1][2]
        return sum(probs[r] * AVG_VALUE[z][r] for r in RARITIES) * mut

    def pearl_rate(self, probs):
        u = UPG[self.rods[self.eq] - 1][3]
        return sum(probs[r] * min(1.0, self.c["pearl"][r] + u) * (2 if False else 1) for r in ("Rare", "Epic", "Legendary"))

    def stall_info(self):
        return STALL[self.stall]

    # ---- one tick of dt seconds
    def step(self, dt):
        c = self.c
        cyc, probs = self.cycle()
        # --- manual catches
        n_man = dt / cyc
        # bad-luck protection modestly raises Rare+ share only in NEW config (+~6% relative rare+ yield)
        bl = 1.06 if c["bad_luck"] else 1.0
        val = self.fish_value(probs)
        if c["bad_luck"]:
            val *= 1.0 + (bl - 1.0) * 0.6
        avg_xp = sum(probs[r] * XP_BY_RARITY[r] for r in RARITIES)
        xp = n_man * avg_xp * c["xp_src"]["Rod"]
        fish_value_total = n_man * val
        fish_n = n_man
        pearls = n_man * self.pearl_rate(probs) * bl

        # --- auto rods (capped by bucket drain: player empties every ~10 min)
        if self.spots > 0:
            cap_per_hr = BUCKET[self.bucket] * 6
            auto_n = 0.0
            for i in range(self.spots):
                rid = self.spot_rod[i]
                lvl = self.rods.get(rid, 1)
                iv = max(c["auto_floor"], round(AUTO_BY_ROD[rid] * c["auto_scale"] * UPG[lvl - 1][1], 1))
                auto_n += dt / iv
            auto_n = min(auto_n, cap_per_hr * dt / 3600)
            aprobs = rarity_probs(c, ROD_BASE[self.spot_rod[0]][0] + (0.35 if self.boat else 0))
            aval = sum(aprobs[r] * AVG_VALUE[self.zone()][r] for r in RARITIES) * 1.1
            fish_value_total += auto_n * aval
            fish_n += auto_n
            xp += auto_n * sum(aprobs[r] * XP_BY_RARITY[r] for r in RARITIES) * c["xp_src"]["AutoRod"]
        for nid in self.nets:
            nm = next(n for n in c["net_price"] if n[0] == nid)
            n_net = dt / nm[2] * nm[3]
            n_net = min(n_net, BUCKET[self.bucket] * 6 * dt / 3600 * 0.5)
            fish_value_total += n_net * AVG_VALUE[self.zone()]["Common"]
            fish_n += n_net
            xp += n_net * XP_BY_RARITY["Common"] * c["xp_src"]["Net"]

        # --- market throughput caps what can be SOLD (customers per interval, multi-buy with 8+ stock)
        iv, stock = self.stall_info()
        per_cust = 1.0 + (1.3 if stock >= 10 else 0.0)
        sell_cap = dt / iv * per_cust
        sold_frac = min(1.0, sell_cap / fish_n) if fish_n > 0 else 1.0
        self.cash += fish_value_total * sold_frac * 0.92  # market pressure avg

        self.pearls += pearls
        self.xp += xp
        # index discovery: ~1 new species per ~25 catches early, saturating at 27
        self.indexed = min(27.0, self.indexed + fish_n * 0.04 * max(0.0, 1 - self.indexed / 27))
        while self.level < c["max_level"] and self.xp >= c["xp_need"](self.level):
            self.xp -= c["xp_need"](self.level)
            self.level += 1
            self.level_t[self.level] = round(self.t / 3600, 2)
            self.mark(f"Level {self.level}")
        self.t += dt

    def buy_mark(self, label, gate):
        self.mark(label)
        self.gates[label] = gate

    def mark(self, label):
        if label not in self.events:
            self.events[label] = round(self.t / 3600, 2)

    # ---- greedy buying
    def try_buy(self):
        c = self.c
        bought = True
        while bought:
            bought = False
            # rods
            for rid in ROD_ORDER[1:]:
                if rid in self.rods:
                    continue
                p = c["rod_price"][rid]
                if self.level >= c["rod_gate"][rid] and self.cash >= p:
                    self.cash -= p
                    self.rods[rid] = 1
                    if ROD_ORDER.index(rid) > ROD_ORDER.index(self.eq):
                        self.eq = rid
                    self.buy_mark(f"Rod: {rid}", c["rod_gate"][rid])
                    bought = True
            # rod upgrades on equipped rod
            lvl = self.rods[self.eq]
            if lvl < 5:
                tgt = lvl + 1
                base = c["rod_price"].get(self.eq, 0) * c["upg_coef"]
                base = max(85, base) if self.eq != "StarterRod" else max(85, 0)
                coins = max(50, round(base * UPG[tgt - 1][4] / 5) * 5)
                pearls = 0
                if UPG[tgt - 1][5] > 0:
                    order = ROD_ORDER.index(self.eq) + 1
                    pearls = UPG[tgt - 1][5] if order >= 3 else (1 if (order == 2 and tgt >= 5) else 0)
                if self.level >= c["upg_gate"][tgt] and self.cash >= coins and self.pearls >= pearls:
                    self.cash -= coins
                    self.pearls -= pearls
                    self.rods[self.eq] = tgt
                    self.buy_mark(f"{self.eq} upgrade Lv.{tgt}", c["upg_gate"][tgt])
                    bought = True
            # bag
            if self.bag < 4:
                nb = self.bag + 1
                if self.level >= c["bag_gate"][nb] and self.cash >= c["bag_price"][nb]:
                    self.cash -= c["bag_price"][nb]
                    self.bag = nb
                    self.buy_mark(f"Bag: tier {nb + 1}", c["bag_gate"][nb])
                    bought = True
            # auto rod spots
            if self.spots < 3:
                price, gate = c["spots"][self.spots]
                if self.bag >= 1 and self.level >= gate and self.cash >= price:
                    self.cash -= price
                    self.spots += 1
                    self.spot_rod.append("StarterRod")
                    self.buy_mark(f"Auto-Rod spot #{self.spots}", gate)
                    bought = True
            # swap auto rods to best owned
            for i in range(self.spots):
                best = max(self.rods, key=lambda r: ROD_ORDER.index(r))
                if best != self.spot_rod[i] and ROD_ORDER.index(best) > ROD_ORDER.index(self.spot_rod[i]):
                    p = c["swap_price"].get(best, 0)
                    if self.cash >= p:
                        self.cash -= p
                        self.spot_rod[i] = best
                        bought = True
            # bucket / stall / aquarium (aquarium is a cosmetic-ish bonus; skip in income model)
            if self.bucket < 2 and self.spots > 0:
                price, gate = c["bucket"][self.bucket]
                if self.level >= gate and self.cash >= price:
                    self.cash -= price
                    self.bucket += 1
                    self.buy_mark(f"Bucket Lv.{self.bucket + 1}", gate)
                    bought = True
            if self.stall < 3:
                price, gate = c["stall"][self.stall]
                if self.level >= gate and self.cash >= price:
                    self.cash -= price
                    self.stall += 1
                    self.buy_mark(f"Stall Lv.{self.stall + 1}", gate)
                    bought = True
            # nets
            for nid, price, _, _, gate in c["net_price"]:
                if nid not in self.nets and self.level >= gate and self.cash >= price:
                    self.cash -= price
                    self.nets.append(nid)
                    self.buy_mark(f"Net: {nid}", gate)
                    bought = True
            # boats
            if self.boat < 3:
                name, price, pearls, gate = c["boat"][self.boat]
                idx_ok = (name != "Trawler") or self.indexed >= c["index_req_trawler"]
                if self.level >= gate and self.cash >= price and self.pearls >= pearls and idx_ok:
                    self.cash -= price
                    self.pearls -= pearls
                    self.boat += 1
                    self.buy_mark(f"Boat: {name}", gate)
                    bought = True

    def run(self):
        dt = 20.0
        while self.t < self.hours * 3600:
            self.step(dt)
            self.try_buy()
        return self.events


def report(cfg):
    s = Sim(cfg)
    ev = s.run()
    return ev, s


def main():
    old_ev, old_s = report(old_cfg())
    new_ev, new_s = report(new_cfg())
    if "--json" in sys.argv:
        print(json.dumps({"old": old_ev, "new": new_ev}, indent=2))
        return
    keys = []
    for k in list(old_ev) + list(new_ev):
        if k not in keys:
            keys.append(k)
    order = [k for k in keys if not k.startswith("Level")]
    levels = sorted([k for k in keys if k.startswith("Level")], key=lambda x: int(x.split()[1]))
    print(f"{'Milestone':36}{'OLD (h)':>10}{'NEW (h)':>10}{'x slower':>10}")
    print("-" * 66)
    def line(k):
        o, n = old_ev.get(k), new_ev.get(k)
        ratio = f"{n / o:.1f}x" if o and n else ""
        print(f"{k:36}{(str(o) if o is not None else '-'):>10}{(str(n) if n is not None else 'never'):>10}{ratio:>10}")
    for k in levels:
        if int(k.split()[1]) in (3, 5, 8, 10, 15, 20, 25, 30, 32, 35, 40):
            line(k)
    print("-" * 66)
    for k in sorted(order, key=lambda k: new_ev.get(k, 1e9)):
        line(k)
    print()
    print("Gate lag (NEW): hours between level unlock and actual purchase.  >0 = cash is the brake, ~0 = level is the brake")
    for k, g in sorted(new_s.gates.items(), key=lambda kv: new_ev.get(kv[0], 0)):
        if g <= 1:
            continue
        unlock = new_s.level_t.get(g)
        buy = new_ev.get(k)
        if unlock is not None and buy is not None:
            print(f"  {k:34} gate Lv.{g:<3} unlock {unlock:6.2f}h  bought {buy:6.2f}h  lag {buy - unlock:+6.2f}h")
    print()
    print(f"After 40h  OLD: level {old_s.level}, cash {old_s.cash:,.0f}   NEW: level {new_s.level}, cash {new_s.cash:,.0f}")


if __name__ == "__main__":
    main()
