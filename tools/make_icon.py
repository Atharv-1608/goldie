"""Draws the app icon from the sitting picture. Usage: make_icon.py <sitFront.png> <AppIcon.icns>"""
import sys
from PIL import Image, ImageDraw

S = 2048
sky = Image.new("RGB", (1, S))
for y in range(S):
    sky.putpixel((0, y), tuple(round(a + (b - a) * y / S) for a, b in zip((196, 226, 250), (104, 164, 224))))
shape = Image.new("L", (S, S))
ImageDraw.Draw(shape).rounded_rectangle((200, 200, 1848, 1848), 370, fill=255)
icon = Image.new("RGBA", (S, S))
icon.paste(sky.resize((S, S)), (0, 0), shape)

dog = Image.open(sys.argv[1]).convert("RGBA")
top = dog.getbbox()[1]
k = S / dog.width * 2.05
layer = Image.new("RGBA", (S, S))
layer.paste(dog.resize((round(dog.width * k), round(dog.height * k)), Image.LANCZOS),
            (round(S / 2 - dog.width / 2 * k), round(330 - top * k)))
layer.putalpha(Image.composite(layer.getchannel("A"), Image.new("L", (S, S)), shape))
icon.alpha_composite(layer)
icon.resize((1024, 1024), Image.LANCZOS).save(sys.argv[2])
