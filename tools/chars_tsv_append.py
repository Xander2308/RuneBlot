"""One-off: append rig columns (rig_task_id, rig_height_m, game_asset) to tools/meshy_battle.tsv.
Idempotent (does nothing if the columns already exist)."""
P = "tools/meshy_battle.tsv"
RIG = {
    "warrior": ("01a23c1a-dbea-7727-bc52-8609e2a39cbd", "1.0"),
    "spearman": ("01a23c1a-eef5-76b7-8202-9dead22c03e9", "1.0"),
    "archer": ("01a23c1b-02e7-72b2-9044-aa14c48fcca1", "1.0"),
    "mage": ("01a23c1b-14e0-708c-852b-f5f6dbec9ccb", "1.0"),
    "saxon": ("01a23c1b-2709-74ae-a845-5aab84a59d0e", "1.0"),
    "brute": ("01a23c1b-3e01-72f3-b90e-34704bcdc99e", "1.15"),
}
lines = open(P).read().rstrip("\n").split("\n")
if "rig_task_id" not in lines[0]:
    out = []
    for i, line in enumerate(lines):
        c = line.split("\t")
        if i == 0:
            c += ["rig_task_id", "rig_height_m", "game_asset"]
        elif c[0] in RIG:
            c += [RIG[c[0]][0], RIG[c[0]][1], "assets/chars/%s.glb" % c[0]]
        else:
            c += ["", "", ""]
        out.append("\t".join(c))
    open(P, "w").write("\n".join(out) + "\n")
print(open(P).read().split("\n")[1])
