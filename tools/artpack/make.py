"""Builds the pack an artist needs to redraw the game's art.

    uv run --with pillow python tools/artpack/make.py OUT_DIR

It copies the current art into OUT_DIR grouped by kind, writes a brief
that lists every piece once (crops and resizes are ours to do), and makes
a contact sheet as a PDF and as one tall PNG.
"""
import os
import shutil
import sys
from PIL import Image, ImageDraw, ImageFont

OUT = sys.argv[1]
ART = 'assets/art'
FONT = 'assets/fonts/AtkinsonHyperlegible-Regular.ttf'
TITLE = 'assets/fonts/IMFeENrm28P.ttf'

# (group, how to deliver it, [(file, name, note)])
GROUPS = [
    ('1-scenes', 'Scenes',
     'Full pictures that fill the screen. Paint each once, wide (16:9), at '
     '3840 x 2160 or larger, with nothing important in the outer tenth. We '
     'crop every other shape from these, including the store banner.',
     [
         ('title.jpg', 'Title scene',
          'The apprentice plays the old Archmage by candlelight. Used on the '
          'title screen and the website. This one is square in the game; '
          'paint it wide and keep the two players and the board inside a '
          'centred square.'),
         ('intro_plain.jpg', 'Story 1: "Most folk play mancala."',
          'Two ordinary people at a kitchen table with a plain board and '
          'grey stones.'),
         ('intro_wizard.jpg', 'Story 2: "Wizards play it differently."',
          'Two young wizards, gem stones, magic in the air. Also cropped '
          'for the store banner, so leave calm space low in the middle for '
          'the game\'s name.'),
         ('intro_stone.jpg', 'Story 3: a stone rolls away',
          'A wizard at a window watches a glowing stone roll down the road '
          'toward a distant tower.'),
         ('intro_seat.jpg', 'Story 4: the empty seat',
          'Wizards at tea round a very long board, with one chair empty.'),
         ('intro_long.jpg', 'Story 5: the Long Game',
          'The land itself is a mancala board: pits in the hills, each with '
          'a glowing stone, a river down the middle.'),
         ('intro_archmage.jpg', 'Story 6: the letter is delivered',
          'The Archmage reads the apprentice\'s letter; a kettle is on. The '
          'same Archmage as the portrait and the title scene.'),
         ('intro_home.jpg', 'Story 7: the stone comes home',
          'The apprentice sets the glowing stone into the Great Board while '
          'the Archmage looks on.'),
         ('biome_wood.jpg', 'Land 1: Russetwood',
          'Autumn woodland, warm and open. A backdrop: the middle stays '
          'pale and quiet because text and a path sit over it.'),
         ('biome_mire.jpg', 'Land 2: Lanternmire',
          'A misty marsh at dusk with lantern lights. Backdrop, as above.'),
         ('biome_peak.jpg', 'Land 3: Cloudstair',
          'Snowy mountains under storm cloud, the tower in sight. Backdrop, '
          'as above.'),
     ]),
    ('2-wizards', 'Wizards',
     'Head-and-shoulders portraits, one each, on a transparent or plain '
     'white ground, square, 1500 x 1500 or larger. They are shown small '
     '(about a thumbnail) and large (a third of the screen), so a clear '
     'hat shape and face matter most. The same sixteen need to look like '
     'one cast.',
     [
         ('wiz_player.png', 'The apprentice (the player)',
          'A child in a teal hat with a gold star, satchel and a sealed '
          'letter. Also the app icon and profile picture, so please give '
          'this one a little more of the body, down to the satchel.'),
         ('wiz_tutor.png', 'The teacher', 'Kindly, round glasses, patched yellow hat. Teaches the tutorial.'),
         ('wiz_brindle.png', 'Brindle the Star Pupil', 'Russetwood. A keen child apprentice, green hat.'),
         ('wiz_thistle.png', 'Thistle the Trickster', 'Russetwood. A grinning goblin in a patched red hat.'),
         ('wiz_fern.png', 'Fern the Forager', 'Russetwood. Mossy hat with mushrooms and ferns.'),
         ('wiz_morwen.png', 'Morwen the Hedge-witch', 'Russetwood boss. Twigs and brambles, purple hat.'),
         ('wiz_nyx.png', 'Nyx the Dream-eater', 'Russetwood boss. Asleep, lilac hair, moths.'),
         ('wiz_pip.png', 'Pip the Pond-witch', 'Lanternmire. Red plaits, lily-pad hat with a frog.'),
         ('wiz_bram.png', 'Bram the Bog Hermit', 'Lanternmire. Old, mossy beard with mushrooms.'),
         ('wiz_sedge.png', 'Sedge the Eel-charmer', 'Lanternmire. Reed hat, moustache, an eel about the shoulders.'),
         ('wiz_vesper.png', 'Vesper the Pale Countess', 'Lanternmire boss. Pale, elegant, black and red. Friendly-spooky, not frightening.'),
         ('wiz_grimsby.png', 'Grimsby the Fenstone Warden', 'Lanternmire boss. Stern, grey, armour of cracked stone.'),
         ('wiz_garrick.png', 'Garrick the Tinkerer', 'Cloudstair. Ginger beard, goggles and cogs on an orange hat.'),
         ('wiz_odalys.png', 'Odalys the Star-reader', 'Cloudstair. Reading a star book, starry blue hat.'),
         ('wiz_sigrun.png', 'Sigrun the Frost-singer', 'Cloudstair. Fair plaits, fur-trimmed ice-blue hat, scarf.'),
         ('wiz_quillon.png', 'Quillon the Archmage', 'The last rival. He also appears in the title scene and story scenes 6 and 7. Today\'s pictures of him disagree with each other; please make him one man throughout.'),
     ]),
    ('3-familiars', 'Familiars',
     'Small animal companions, whole body, one each, on a transparent or '
     'plain white ground, square, 1000 x 1000 or larger. Shown at about '
     'the size of a fingertip, so strong simple shapes.',
     [
         ('fam_owl.png', 'Lantern Owl', 'Carries a lantern.'),
         ('fam_toad.png', 'Bog Toad', ''),
         ('fam_fox.png', 'Ember Fox', 'Tail tip alight.'),
         ('fam_raven.png', 'Hoarding Raven', ''),
         ('fam_cat.png', 'Coin Cat', 'Round, holding a gold coin.'),
         ('fam_moth.png', 'Dusk Moth', ''),
         ('fam_snail.png', 'Patient Snail', 'Wears a tiny wizard hat.'),
         ('fam_salamander.png', 'Salamander', 'Fire-coloured.'),
         ('fam_rat.png', 'Pack Rat', 'Hugging an armful of buttons and trinkets.'),
         ('fam_drake.png', 'Storm Drake', 'A small, cute dragon with sparks.'),
         ('fam_hare.png', 'Star Hare', 'White, a star on its brow.'),
         ('fam_magpie.png', 'Magpie', 'Something shiny in its beak.'),
         ('fam_hedgehog.png', 'Bristle Hedgehog', ''),
         ('fam_bat.png', 'Dusk Bat', ''),
         ('fam_scarab.png', 'Rune Scarab', 'A teal beetle.'),
     ]),
    ('4-objects', 'Stones and small objects',
     'Single objects on a transparent or plain white ground. Several can '
     'share one sheet with space between them; we cut them apart. About '
     '600 px across each is plenty.',
     [
         ('stone_blue.png', 'Plain stone', 'One smooth glass pebble is enough: we recolour it for the five colours shown next.'),
         ('stone_green.png', '(plain stone, green)', 'Ours to recolour from the one above.'),
         ('stone_rose.png', '(plain stone, rose)', 'Ours to recolour.'),
         ('stone_amber.png', '(plain stone, amber)', 'Ours to recolour.'),
         ('stone_plum.png', '(plain stone, plum)', 'Ours to recolour.'),
         ('stone_ember.png', 'Ember stone', 'A pale stone with a flame in it. Must read differently from a plain stone by shape or mark, not only by colour.'),
         ('stone_star.png', 'Star stone', 'A pale stone marked with a star. Same rule.'),
         ('stone_gold.png', 'Gold stone', 'A gold pebble. Same rule.'),
         ('coin.png', 'Gold coin', 'The money counter.'),
         ('boon_vigor.png', 'Boon: Vigor', 'A red potion with a heart stopper.'),
         ('boon_focus.png', 'Boon: Focus', 'A crystal ball.'),
         ('boon_feather.png', 'Boon: Phoenix Feather', 'A flame-coloured feather.'),
         ('boon_perch.png', 'Boon: Spare Perch', 'A small bird on a perch: room for one more familiar.'),
         ('spell_gust.png', 'Spell: Gust', 'A puff of wind with a face.'),
         ('spell_kindle.png', 'Spell: Kindle', 'A small fire.'),
         ('spell_mend.png', 'Spell: Mend', 'A green healing potion.'),
         ('spell_mirror.png', 'Spell: Mirror', 'A hand mirror.'),
         ('rune_power.png', 'Rune of Power', 'A carved stone with a lightning mark.'),
         ('rune_plenty.png', 'Rune of Plenty', 'A carved stone with a sprout.'),
         ('rune_ward.png', 'Warding Rune', 'A carved stone with a spiral mark.'),
     ]),
    ('5-board', 'The board',
     'The pieces the board is built from. The game draws twelve pits and '
     'two stores over the wood, so one of each is all that is needed.',
     [
         ('pit.png', 'A pit', 'One wooden bowl seen from above, on a transparent or white ground, about 800 px.'),
         ('store.png', 'A store', 'One long wooden trough seen from above, upright, about 700 x 1600.'),
         ('wood.jpg', 'Board wood', 'A plain wash of wood grain with no objects, wide, 3840 x 2160. Stones and numbers sit on it, so keep it even.'),
         ('paper.jpg', 'Paper', 'The pale paper every screen sits on, wide, 3840 x 2160. Very quiet: text is read over it.'),
     ]),
]

SKIP_IN_COUNT = {'stone_green.png', 'stone_rose.png', 'stone_amber.png', 'stone_plum.png'}


def font(size, title=False):
    return ImageFont.truetype(TITLE if title else FONT, size)


def wrap(draw, text, f, width):
    lines, line = [], ''
    for word in text.split():
        t = (line + ' ' + word).strip()
        if draw.textlength(t, font=f) <= width:
            line = t
        else:
            if line:
                lines.append(line)
            line = word
    if line:
        lines.append(line)
    return lines


def thumb(path, box):
    im = Image.open(path).convert('RGBA')
    im.thumbnail(box, Image.LANCZOS)
    bg = Image.new('RGB', box, (255, 255, 255))
    bg.paste(im, ((box[0] - im.width) // 2, (box[1] - im.height) // 2), im)
    return bg


def main():
    if os.path.exists(OUT):
        shutil.rmtree(OUT)
    os.makedirs(OUT)
    total = sum(1 for g in GROUPS for p in g[3] if p[0] not in SKIP_IN_COUNT)

    # Reference files, numbered so they sort in the order of the brief.
    brief = [
        '# Mancala Wizards: art to redraw',
        '',
        'Mancala Wizards is a cozy, kid-friendly storybook game: an apprentice '
        'delivers a letter to the Archmage, and every wizard on the road will '
        'only point the way after a game of mancala. Nobody is hurt and '
        'nothing is frightening; a beaten wizard tips their hat.',
        '',
        f'This pack shows every picture the game uses, {total} pieces in all. '
        'The pictures here are what is in the game today, as a guide to what '
        'each piece is and how it is used. They are not a style to copy: the '
        'point is your own style, kept consistent across the set.',
        '',
        '## How to deliver',
        '',
        '- **One master per piece.** Please do not make sizes, crops, icons '
        'or banners. We cut all of those from your masters.',
        '- **Scenes:** wide (16:9), 3840 x 2160 or larger.',
        '- **Characters, animals and objects:** on a transparent ground if '
        'you can, otherwise plain white with a clear edge. Layered files are '
        'welcome but not needed.',
        '- **Small objects can share a sheet**, spaced apart.',
        '- **File type:** PNG (or PSD/TIFF). Name each file as it is named in '
        'this pack.',
        '- **Colour is never the only clue.** Where two things differ in the '
        'game (the special stones, for one), they must differ in shape or '
        'mark as well.',
        '- **Warm paper tones** suit the game: its screens are pale paper '
        'with dark brown ink text.',
        '- **Recurring characters** should be recognisably the same person '
        'wherever they appear: the apprentice (portrait, title and story '
        'scenes 6 and 7) and the Archmage.',
        '',
        '## The pieces',
        '',
    ]
    n = 0
    cells = []  # (group title, [(image path, label, note)])
    for folder, title, how, pieces in GROUPS:
        os.makedirs(f'{OUT}/{folder}')
        count = sum(1 for p in pieces if p[0] not in SKIP_IN_COUNT)
        brief += [f'### {title} ({count})', '', how, '']
        row = []
        for file, name, note in pieces:
            ours = file in SKIP_IN_COUNT
            if not ours:
                n += 1
            tag = f'{n:02d}' if not ours else f'{n:02d}x'
            dest = f'{folder}/{tag}-{file}'
            shutil.copyfile(f'{ART}/{file}', f'{OUT}/{dest}')
            num = f'{n}.' if not ours else '-'
            brief.append(f'{num} **{name}** (`{dest}`){": " + note if note else ""}')
            row.append((f'{OUT}/{dest}', (f'{n}. ' if not ours else '') + name, note))
        brief.append('')
        cells.append((title, how, row))
    brief += [
        '## What we make from your masters',
        '',
        '- The app icon and profile picture, from the apprentice.',
        '- The store banner, from story scene 2.',
        '- Every phone size and shape, and all the small versions.',
        '',
    ]
    with open(f'{OUT}/BRIEF.md', 'w') as f:
        f.write('\n'.join(brief))
    with open(f'{OUT}/BRIEF.txt', 'w') as f:
        f.write('\n'.join(l.replace('**', '').replace('`', '').lstrip('#').strip()
                          if l.startswith('#') else l.replace('**', '').replace('`', '')
                          for l in brief))

    # Contact sheet pages, A4 landscape at 150 dpi.
    W, H, M = 1754, 1240, 60
    pages = []
    page = Image.new('RGB', (W, H), 'white')
    d = ImageDraw.Draw(page)
    y = M

    def new_page():
        nonlocal page, d, y
        pages.append(page)
        page = Image.new('RGB', (W, H), 'white')
        d = ImageDraw.Draw(page)
        y = M

    d.text((M, y), 'Mancala Wizards: art to redraw', font=font(54, True), fill=(40, 30, 25))
    y += 78
    for line in wrap(d, f'{total} pieces. One master each; we do every crop and size. '
                     'Shown here as a guide to what each piece is, not a style to copy. '
                     'Details are in BRIEF.md.', font(24), W - 2 * M):
        d.text((M, y), line, font=font(24), fill=(70, 60, 55))
        y += 32
    y += 14
    for title, how, row in cells:
        scenes = title == 'Scenes'
        cols = 4 if scenes else 8
        gap = 16
        cw = (W - 2 * M - gap * (cols - 1)) // cols
        ih = round(cw * 9 / 16) if scenes else cw
        lf = font(17)
        ch = ih + 62
        if y + 60 + ch > H - M:
            new_page()
        d.text((M, y), title, font=font(34, True), fill=(40, 30, 25))
        y += 46
        for line in wrap(d, how, font(18), W - 2 * M)[:3]:
            d.text((M, y), line, font=font(18), fill=(90, 80, 75))
            y += 24
        y += 8
        for i, (path, label, _) in enumerate(row):
            c = i % cols
            if c == 0 and i > 0:
                y += ch
            if c == 0 and y + ch > H - M:
                new_page()
                d.text((M, y), f'{title}, continued', font=font(26, True), fill=(40, 30, 25))
                y += 40
            x = M + c * (cw + gap)
            page.paste(thumb(path, (cw, ih)), (x, y))
            d.rectangle((x, y, x + cw - 1, y + ih - 1), outline=(205, 195, 180))
            for k, line in enumerate(wrap(d, label, lf, cw)[:3]):
                d.text((x, y + ih + 4 + k * 19), line, font=lf, fill=(40, 30, 25))
        y += ch + 18
    pages.append(page)
    pages[0].save(f'{OUT}/contact-sheet.pdf', save_all=True, append_images=pages[1:], resolution=150)
    tall = Image.new('RGB', (W, H * len(pages)), 'white')
    for i, p in enumerate(pages):
        tall.paste(p, (0, i * H))
    tall.save(f'{OUT}/contact-sheet.png')
    print(f'{total} pieces, {len(pages)} sheet pages, in {OUT}')


main()
