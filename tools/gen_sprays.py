## Genera los PNG de sprays (assets/sprays/) para Broke Strike.
## Estilo tactico: blanco/ambar #fcaf17 sobre transparente, 256x256 RGBA.
## Uso: python3 tools/gen_sprays.py
from PIL import Image, ImageDraw, ImageFont
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprays")
FONT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui", "fonts_archivo_black.ttf")
AMBER = (252, 175, 23, 255)
WHITE = (240, 240, 238, 255)
S = 256


def _font(size):
    return ImageFont.truetype(FONT, size)


def spray_logo():
    ## Monograma BS dentro de un anillo de mira.
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([28, 28, 228, 228], outline=AMBER, width=14)
    d.ellipse([52, 52, 204, 204], outline=(252, 175, 23, 140), width=5)
    f = _font(96)
    tb = d.textbbox((0, 0), "BS", font=f)
    d.text(((S - (tb[2] - tb[0])) / 2 - tb[0], (S - (tb[3] - tb[1])) / 2 - tb[1]), "BS",
           font=f, fill=WHITE)
    for ang in range(4):
        d.line([128, 6, 128, 26], fill=AMBER, width=12) if ang == 0 else None
    # marcas de mira (4 puntas)
    d.line([128, 2, 128, 22], fill=AMBER, width=12)
    d.line([128, 234, 128, 254], fill=AMBER, width=12)
    d.line([2, 128, 22, 128], fill=AMBER, width=12)
    d.line([234, 128, 254, 128], fill=AMBER, width=12)
    return im


def spray_skull():
    ## Calavera simple low-poly (blancos + cuencas oscuras semitransparentes).
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # craneo
    d.ellipse([56, 34, 200, 168], fill=WHITE)
    # mandibula
    d.rounded_rectangle([92, 150, 164, 206], radius=18, fill=WHITE)
    # cuencas
    d.ellipse([84, 92, 122, 130], fill=(15, 15, 18, 255))
    d.ellipse([134, 92, 172, 130], fill=(15, 15, 18, 255))
    # nariz triangulo
    d.polygon([(128, 138), (116, 164), (140, 164)], fill=(15, 15, 18, 255))
    # dientes
    for x in range(104, 156, 14):
        d.line([x, 172, x, 200], fill=(15, 15, 18, 255), width=5)
    # marcas tactico en la frente
    d.line([88, 60, 168, 60], fill=AMBER, width=10)
    return im


def spray_target():
    ## Blanco de tiro con centro ambar y cruces.
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([20, 20, 236, 236], outline=WHITE, width=16)
    d.ellipse([62, 62, 194, 194], outline=AMBER, width=14)
    d.ellipse([104, 104, 152, 152], fill=AMBER)
    d.line([128, 0, 128, 44], fill=WHITE, width=14)
    d.line([128, 212, 128, 256], fill=WHITE, width=14)
    d.line([0, 128, 44, 128], fill=WHITE, width=14)
    d.line([212, 128, 256, 128], fill=WHITE, width=14)
    return im


def spray_tag():
    ## Rótulo BROKE STRIKE inclinado estilo graffiti militar.
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.rounded_rectangle([12, 86, 244, 170], radius=10, fill=(11, 11, 12, 210),
                         outline=AMBER, width=6)
    f = _font(34)
    ld.text((26, 96), "BROKE", font=f, fill=WHITE)
    ld.text((26, 128), "STRIKE", font=f, fill=AMBER)
    layer = layer.rotate(-6, center=(128, 128), resample=Image.BICUBIC)
    im.alpha_composite(layer)
    return im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fn in [("spray_logo.png", spray_logo), ("spray_skull.png", spray_skull),
                     ("spray_target.png", spray_target), ("spray_tag.png", spray_tag)]:
        fn().save(os.path.join(OUT, name))
        print("ok", name)
