"""Draws docs/img/value-by-country.png for the README.

The numbers are copied by hand from analysis/01_readme_questions.sql (question 1, run on the
full 2025 load), so re-run that query and update VALUES if the data is reloaded.
Needs matplotlib, which is not in requirements.txt because the pipeline itself does not use it:
    pip install matplotlib
    python scripts/make_results_chart.py
"""
import matplotlib.pyplot as plt

# (label, clean total in billion EUR, share of notices with a usable value or None)
VALUES = [
    ("France", 182.8, 92),
    ("Germany", 74.1, 54),
    ("Austria", 45.2, 90),
    ("Joint purchases (several countries)", 3.0, None),
]

INK, MUTED, BAR, SURFACE = "#191919", "#666666", "#257de0", "#ffffff"

fig, ax = plt.subplots(figsize=(8, 3.2), dpi=200, facecolor=SURFACE)
ax.set_facecolor(SURFACE)
labels = [v[0] for v in VALUES][::-1]
totals = [v[1] for v in VALUES][::-1]
cover = [v[2] for v in VALUES][::-1]

ax.barh(labels, totals, height=0.5, color=BAR)
for i, (t, c) in enumerate(zip(totals, cover)):
    text = f"{t:.1f} bn EUR" + (f"  ·  value in {c}% of notices" if c is not None else "")
    ax.text(t + 3, i, text, va="center", fontsize=9, color=INK)

ax.set_xlim(0, 330)
ax.set_xticks([])
for s in ("top", "right", "bottom"):
    ax.spines[s].set_visible(False)
ax.spines["left"].set_color("#cccccc")
ax.tick_params(axis="y", length=0, labelsize=9.5, labelcolor=INK)
ax.set_title("Reported contract value, 2025 award notices (usable values only)",
             loc="left", fontsize=10.5, color=INK, pad=12)
fig.text(0.01, 0.01, "Source: TED. Germany's total is low partly because under half of its notices carry a usable value.",
         fontsize=7.5, color=MUTED)
fig.tight_layout(rect=(0, 0.04, 1, 1))
fig.savefig("docs/img/value-by-country.png", facecolor=SURFACE)
