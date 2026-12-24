"""Builds the pictures in docs/images from the CI screenshots.
Usage: python tool/readme_images.py <screenshots folder>"""
import sys
from PIL import Image, ImageDraw

SRC = sys.argv[1]
W, H, GAP, R = 390, 844, 36, 44

def phone(name):
    im = Image.open(f'{SRC}/{name}.png').convert('RGB').resize((W, H), Image.LANCZOS)
    big = Image.new('L', (W * 4, H * 4), 0)
    ImageDraw.Draw(big).rounded_rectangle((0, 0, W * 4 - 1, H * 4 - 1), R * 4, fill=255)
    im.putalpha(big.resize((W, H), Image.LANCZOS))
    edge = Image.new('RGBA', (W * 2 + 12, H * 2 + 12), (0, 0, 0, 0))
    ImageDraw.Draw(edge).rounded_rectangle((0, 0, W * 2 + 11, H * 2 + 11), R * 2 + 6, fill='#7FA59E')
    out = edge.resize((W + 6, H + 6), Image.LANCZOS)
    out.alpha_composite(im, (3, 3))
    return out

def row(out, names, bg):
    s = Image.new('RGBA', (len(names) * (W + 6 + GAP) + GAP, H + 6 + 2 * GAP), (0, 0, 0, 0))
    d = Image.new('L', (s.width * 2, s.height * 2), 0)
    ImageDraw.Draw(d).rounded_rectangle((0, 0, d.width - 1, d.height - 1), 80, fill=255)
    s.paste(Image.new('RGBA', s.size, bg), (0, 0), d.resize(s.size, Image.LANCZOS))
    for i, n in enumerate(names):
        s.alpha_composite(phone(n), (GAP + i * (W + 6 + GAP), GAP))
    s.save(f'docs/images/{out}.png')

row('main', ['ar-teal-light-today-part', 'ar-teal-light-quiz-wrong', 'ar-teal-light-day-complete', 'ar-teal-light-hifz'], '#CFE8E4')
row('reader', ['ar-teal-light-player', 'ar-teal-light-verse-saadi', 'ar-teal-light-khatma', 'ar-teal-light-new-hifz'], '#E6F1EF')
row('themes', ['ar-teal-dark-today-part', 'ar-teal-dark-player', 'ar-mushaf-light-today-part', 'ar-minimal-light-hifz'], '#0D362F')
row('english', ['en-teal-light-today', 'en-teal-light-verse-en', 'en-teal-light-results', 'en-teal-light-milestone-card'], '#CFE8E4')
