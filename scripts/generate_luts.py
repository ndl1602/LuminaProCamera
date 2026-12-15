import math
import os

SIZE = 33
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Resources", "LUTs")


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else (hi if v > hi else v)


def s_curve(x, strength=0.18):
    # Smooth filmic S-curve around 0.5
    return clamp(x + strength * math.sin(2.0 * math.pi * (x - 0.5)) * (x * (1.0 - x) * 2.2))


def mix(a, b, t):
    return a * (1.0 - t) + b * t


def adjust_sat(r, g, b, sat):
    luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
    return (
        clamp(luma + (r - luma) * sat),
        clamp(luma + (g - luma) * sat),
        clamp(luma + (b - luma) * sat),
    )


def fuji_classic_chrome(r, g, b):
    # Filmic S-curve with gentle shadow lift
    r, g, b = s_curve(r, 0.22), s_curve(g, 0.22), s_curve(b, 0.22)
    r = mix(0.025, 0.98, r)
    g = mix(0.028, 0.975, g)
    b = mix(0.035, 0.96, b)
    # Desaturate slightly, shift blues slightly toward cyan, warm highlights
    r, g, b = adjust_sat(r, g, b, 0.84)
    luma = 0.299 * r + 0.587 * g + 0.114 * b
    # Cyan-ish blues & muted greens
    g_out = clamp(g + 0.015 * b - 0.012 * (1.0 - luma))
    r_out = clamp(r + 0.018 * luma - 0.01 * (1.0 - luma))
    b_out = clamp(b + 0.022 * (1.0 - luma) - 0.018 * luma)
    return r_out, g_out, b_out


def kodak_portra_400(r, g, b):
    # Airy lifted shadows, soft highlight rolloff
    r = clamp(0.04 + 0.93 * s_curve(r, 0.10))
    g = clamp(0.035 + 0.935 * s_curve(g, 0.10))
    b = clamp(0.03 + 0.91 * s_curve(b, 0.10))
    # Warm golden skin tones & pastel highlights
    luma = 0.299 * r + 0.587 * g + 0.114 * b
    r = clamp(r + 0.032 * (0.3 + luma) - 0.01 * b)
    g = clamp(g + 0.014 * luma)
    b = clamp(b - 0.024 * luma + 0.012 * (1.0 - luma))
    return adjust_sat(r, g, b, 0.94)


def ricoh_gr_positive(r, g, b):
    # Punchy street contrast, crisp blacks, rich colors
    r, g, b = s_curve(r, 0.34), s_curve(g, 0.34), s_curve(b, 0.34)
    r, g, b = adjust_sat(r, g, b, 1.18)
    luma = 0.299 * r + 0.587 * g + 0.114 * b
    # Subtle cool shadows, clean crisp highlights
    r = clamp(r + 0.012 * luma - 0.008 * (1.0 - luma))
    b = clamp(b + 0.016 * (1.0 - luma))
    return r, g, b


def leica_monochrome(r, g, b):
    # Red-weighted panchromatic response (glowing skin, dramatic dark skies)
    luma = clamp(0.38 * r + 0.48 * g + 0.14 * b)
    # Rich silver-gelatin contrast curve
    v = s_curve(luma, 0.38)
    v = clamp(v * 1.03 - 0.015)
    return v, v, v


def cine_teal_orange(r, g, b):
    # Kodak 2383 cinema print feel
    r, g, b = s_curve(r, 0.28), s_curve(g, 0.28), s_curve(b, 0.28)
    luma = 0.299 * r + 0.587 * g + 0.114 * b
    shadow_w = (1.0 - luma) ** 1.6
    high_w = luma ** 1.3
    # Push shadows to teal, highlights to warm orange
    r = clamp(r - 0.06 * shadow_w + 0.065 * high_w)
    g = clamp(g + 0.015 * shadow_w + 0.012 * high_w)
    b = clamp(b + 0.075 * shadow_w - 0.055 * high_w)
    return adjust_sat(r, g, b, 1.08)


def golden_hour_pro(r, g, b):
    # Warm sunset glow with soft lifted shadows
    r, g, b = s_curve(r, 0.14), s_curve(g, 0.14), s_curve(b, 0.14)
    r = clamp(0.025 + 0.975 * r)
    g = clamp(0.018 + 0.96 * g)
    b = clamp(0.01 + 0.90 * b)
    luma = 0.299 * r + 0.587 * g + 0.114 * b
    r = clamp(r + 0.055 * (0.4 + 0.6 * luma))
    g = clamp(g + 0.022 * luma)
    b = clamp(b - 0.045 * (0.3 + 0.7 * luma))
    return adjust_sat(r, g, b, 1.06)


def tokyo_night_800t(r, g, b):
    # Tungsten-balanced CineStill 800T night aesthetic
    r, g, b = s_curve(r, 0.25), s_curve(g, 0.25), s_curve(b, 0.25)
    luma = 0.299 * r + 0.587 * g + 0.114 * b
    # Cool blue-cyan base, vibrant red/magenta neon pops
    red_pop = max(0.0, r - max(g, b))
    r_out = clamp(r - 0.04 * (1.0 - luma) + 0.14 * red_pop)
    g_out = clamp(g + 0.01 * (1.0 - luma) - 0.015 * red_pop)
    b_out = clamp(b + 0.075 * (1.0 - luma * 0.5) + 0.03 * red_pop)
    return adjust_sat(r_out, g_out, b_out, 1.12)


LUTS = [
    ("FujiClassicChrome.cube", "Fuji Classic Chrome", fuji_classic_chrome),
    ("KodakPortra400.cube", "Kodak Portra 400", kodak_portra_400),
    ("RicohGRPositive.cube", "Ricoh GR Positive", ricoh_gr_positive),
    ("LeicaMonochrome.cube", "Leica Monochrome", leica_monochrome),
    ("CineTealOrange.cube", "Cine 2383 Teal Orange", cine_teal_orange),
    ("GoldenHourPro.cube", "Golden Hour Pro", golden_hour_pro),
    ("TokyoNight800T.cube", "Tokyo Night 800T", tokyo_night_800t),
]


def write_cube(path, title, fn):
    lines = [
        f'TITLE "{title}"',
        "DOMAIN_MIN 0.0 0.0 0.0",
        "DOMAIN_MAX 1.0 1.0 1.0",
        f"LUT_3D_SIZE {SIZE}",
    ]
    denom = float(SIZE - 1)
    # Adobe .cube & CoreImage order: B outer, G middle, R inner
    for bi in range(SIZE):
        b = bi / denom
        for gi in range(SIZE):
            g = gi / denom
            for ri in range(SIZE):
                r = ri / denom
                ro, go, bo = fn(r, g, b)
                lines.append(f"{ro:.6f} {go:.6f} {bo:.6f}")

    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for filename, title, fn in LUTS:
        out_path = os.path.join(OUT_DIR, filename)
        write_cube(out_path, title, fn)
        print(f"Generated {filename} ({SIZE}^3 = {SIZE**3} entries)")


if __name__ == "__main__":
    main()
