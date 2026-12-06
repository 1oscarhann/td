#!/usr/bin/env python3
"""Round 2 phase 3: the underground as a network of short sections.

Keeps the shop, storeroom, stairwell and the basement landing (B1) from the
current map (columns 0-63), then lays the new sections out to the right,
each in its own pocket of solid rock (a 22-column separator: the camera
never shows the next one). Sections connect by back-wall doors, ladders
(stairs shafts between stacked sections) and the boarded panel.

Writes MAP, DECOR and SECTIONS into scenes/levels/test_level.gd.
"""
import re, sys

LEVEL = sys.argv[1] if len(sys.argv) > 1 else 'scenes/levels/test_level.gd'
SEP = 22
ROWS = 23
BACK = {1: '.', 2: ',', 3: ';', 4: '~'}
SOLID = {1: '#', 2: '%', 3: '%', 4: '%'}

src = open(LEVEL).read()
m = re.search(r'const MAP := \[(.*?)\n\]', src, re.S)
old_rows = re.findall(r'"([^"]*)"', m.group(1))
KEEP = 64                      # columns 0..63: shop, storeroom, stairwell, B1
grid = [list(r[:KEEP]) for r in old_rows]
for r in grid:
    r[KEEP - 1] = r[KEEP - 1] if r[KEEP - 1] in '#%' else '#'
# B1's right wall: column 63 stays open where it was (the F sign sits there);
# make sure the column after it is rock.
for r in grid:
    r.append('#')


def width():
    return len(grid[0])


def extend(n, ch='%'):
    for r in grid:
        r.extend([ch] * n)


def put(col, row, ch):
    grid[row][col] = ch


SECTIONS = []      # dicts: id, zone, x0, x1 (cols, exclusive), floor (row), top
DECOR = []         # (comment, dict-text)
FG = []


def d(typ, col, row, **kw):
    parts = ['"type": "%s"' % typ, '"cell": Vector2i(%d, %d)' % (col, row)]
    for k, v in kw.items():
        if isinstance(v, bool):
            parts.append('"%s": %s' % (k, 'true' if v else 'false'))
        elif isinstance(v, str):
            parts.append('"%s": "%s"' % (k, v))
        elif isinstance(v, tuple):
            parts.append('"%s": Vector2i(%d, %d)' % (k, v[0], v[1]))
        elif isinstance(v, dict):
            inner = ', '.join('"%s": "%s"' % (kk, vv) for kk, vv in v.items())
            parts.append('"%s": {%s}' % (k, inner))
        else:
            parts.append('"%s": %s' % (k, v))
    DECOR.append('{' + ', '.join(parts) + '}')


def section(sid, zone, w, top, floor=19, x0=None, ceil=(), floors=(), crouch=(), solid_rows=None, back=None):
    """Carve a section. ceil/floors: (c0, c1, row) overrides; crouch: (c0, c1).
    back: the back-wall char (default: the zone's)."""
    if x0 is None:
        extend(SEP)
        x0 = width()
        extend(w)
    tops = [top] * w
    flo = [floor] * w
    for c0, c1, row in ceil:
        for c in range(c0, c1 + 1):
            tops[c] = row
    for c0, c1, row in floors:
        for c in range(c0, c1 + 1):
            flo[c] = row
    for c0, c1 in crouch:
        for c in range(c0, c1 + 1):
            tops[c] = flo[c] - 1
    for c in range(w):
        for row in range(tops[c], flo[c] + 1):
            put(x0 + c, row, back or BACK[zone])
    sec = {'id': sid, 'zone': zone, 'x0': x0, 'x1': x0 + w, 'floor': floor, 'top': top}
    SECTIONS.append(sec)
    return sec


def X(sec, c):
    return sec['x0'] + c


# ---------------------------------------------------------------- zone 1
B1 = {'id': 'B1', 'zone': 1, 'x0': 32, 'x1': 64, 'floor': 19, 'top': 16}
SECTIONS.append(B1)
# B1 is the landing at the bottom of the stairs. Every return trip comes down
# here, and it's a little different each time.
d('backdoor', 40, 19, id='b1_b2', to='b2_b1', look='wood')
d('backdoor', 49, 19, id='deeper', to='', look='sealed')
d('landmark', 44, 19, kind='chair', trips={'1': 'turned', '2': 'missing', '3': 'double'})
d('landmark', 54, 19, kind='bucket', trips={'2': 'move:-5', '3': 'missing'})
d('tube', 46, 16)
d('vent', 61, 18)
d('spiders', 61, 18, count=3)
d('sprite', 37, 19, name='stock_boxes')
d('mop', 34, 19)
d('bggrate', 57, 17)
# Hiding spots: zones 1-2 only a few (by the teaching arm, the Cables, the
# hiding lesson, plus the shop freezer and under B1's stairs); zone 3 has one
# within ~150 px of anywhere the Thing patrols; zone 4 none.
d('hide', 8, 8, kind='freezer')          # the shop's chest freezer
d('hide', 56, 19, kind='stairs')

B2 = section('B2', 1, 22, 13)
d('backdoor', X(B2, 2), 19, id='b2_b1', to='b1_b2', look='wood')
d('backdoor', X(B2, 19), 19, id='b2_b3', to='b3_b2')
d('story', X(B2, 6), 19, kind='crisps_stack')
d('story', X(B2, 9), 19, kind='crisps_stack_low')
d('worklight', X(B2, 12), 14, id='safe_b2', pool=30, size=256, energy=1.3)
d('safe', X(B2, 4), 19, to_x=X(B2, 18))
d('landmark', X(B2, 15), 19, kind='trolley')
d('vent', X(B2, 16), 13)
d('bgdoor', X(B2, 13), 18)

# B3 runs straight on into the first tunnel through the boarded panel.
B3 = section('B3', 1, 24, 16, crouch=[(8, 11)], floors=[(15, 17, 20)])
d('backdoor', X(B3, 1), 19, id='b3_b2', to='b2_b3')
d('tube', X(B3, 4), 16)
d('vent', X(B3, 13), 16)
d('bggrate', X(B3, 19), 17)
d('landmark', X(B3, 21), 19, kind='boiler')
d('zonemark', X(B3, 23), 19, zone=1)
put(X(B3, 22), 17, 'F')
# The boarded panel: a 1x2 opening in B3's end wall.
pc = B3['x1']
extend(1 + 24)
put(pc, 18, '.'); put(pc, 19, 'B')
Z21 = section('Z2-1', 2, 24, 14, x0=pc + 1)
put(X(Z21, 0), 19, '0')            # through the boards: zone 2, checkpoint
d('zonemark', X(Z21, 1), 19, zone=2)
d('hush', X(Z21, 4), 19)
d('vent', X(Z21, 9), 14)
d('arm', X(Z21, 9), 19, harmless=True)
d('tube', X(Z21, 13), 14)
d('landmark', X(Z21, 15), 19, kind='cone')
d('hide', X(Z21, 6), 19, kind='pipe')        # by the teaching arm
d('backdoor', X(Z21, 22), 19, id='z21_z23', to='z23_z21')
d('bgdoor', X(Z21, 2), 18)
# The staff room sits above it, up a ladder.
Z22 = section('Z2-2', 2, 14, 4, floor=10, x0=X(Z21, 10))
d('ladder', X(Z22, 8), 10)
for row in range(11, 14):
    put(X(Z22, 8), row, ','); put(X(Z22, 9), row, ',')
d('story', X(Z22, 3), 10, kind='kettle_table')
d('story', X(Z22, 6), 10, kind='rota', above_floor=34)
d('landmark', X(Z22, 11), 10, kind='lockers')
d('worklight', X(Z22, 5), 4, id='safe_staff', pool=24, size=224, energy=1.1)
d('safe', X(Z22, 0), 10, to_x=X(Z22, 13))

# ---------------------------------------------------------------- zone 2
# Its right end is a tall room again (you come in from the lesson room by the
# c26 door), with a low beam just inside the door: round it is a pallet to hide
# behind, out of sight of anything coming through that door after you.
Z23 = section('Z2-3', 2, 28, 16, crouch=[(13, 15)], ceil=[(16, 27, 13), (23, 24, 17)])
d('backdoor', X(Z23, 1), 19, id='z23_z21', to='z21_z23')
d('hush', X(Z23, 6), 19)
d('glimpse', X(Z23, 25), 19, mode='eye')
d('landmark', X(Z23, 8), 19, kind='radio')
d('backdoor', X(Z23, 26), 19, id='z23_z24', to='z24_z23', tight=True)   # the beam's just inside: it squeezes
d('tube', X(Z23, 20), 13)
d('hide', X(Z23, 17), 19, kind='pallet')      # behind the beam, ~2.6 s walk from the door
d('beam', X(Z23, 23), 17, w=2, h=4)

Z24 = section('Z2-4', 2, 22, 14)
d('backdoor', X(Z24, 1), 19, id='z24_z23', to='z23_z24')
d('landmark', X(Z24, 4), 19, kind='clock', above_floor=46)
d('hush', X(Z24, 5), 19)
d('hide', X(Z24, 3), 19, kind='tarp')        # the hiding lesson's spot: right by you when it starts
# The hiding lesson (zone 2, once): it comes in through the far door and walks
# over to the one you came in by. See thing_lesson.gd.
d('lesson', X(Z24, 2), 19, trigger=X(Z24, 2), from_door='z24_z26', exit_door='z24_z23')
d('backdoor', X(Z24, 9), 19, id='z24_z25', to='z25_z24', look='metal')
# THE TAPE: an old door left ajar off the hub, onto a small side room (Z2-7,
# built at the far end of the map: see below). Easy to find, off the route.
d('backdoor', X(Z24, 12), 19, id='z24_z27', to='z27_z24', look='ajar')
d('worklight', X(Z24, 17), 14, id='sil_light', size=288, energy=1.3, pool=60, reveals=True)
d('glimpse', X(Z24, 14), 19, mode='cross', trigger=X(Z24, 6), to=X(Z24, 20))
d('backdoor', X(Z24, 20), 19, id='z24_z26', to='z26_z24')

Z25 = section('Z2-5', 2, 20, 13, ceil=[(3, 4, 17)])   # a low beam just inside the door
d('backdoor', X(Z25, 1), 19, id='z25_z24', to='z24_z25', look='metal', tight=True)
d('cable', X(Z25, 3), 19, to_x=X(Z25, 8), above_floor=30, sag=5, creature=True)
d('cable', X(Z25, 11), 19, to_x=X(Z25, 16), above_floor=30, sag=5)
d('switch', X(Z25, 9), 19, id='passage_door')
d('story', X(Z25, 13), 19, kind='stock_cage')
d('hide', X(Z25, 16), 19, kind='cage')       # by the Cables
d('hide', X(Z25, 11), 19, kind='tarp')       # behind the beam, ~2.9 s walk from the door
d('beam', X(Z25, 3), 17, w=2, h=4)
d('sprite', X(Z25, 17), 19, name='valve_wheel', above_floor=34)
d('pipe', X(Z25, 0), 19, to_x=X(Z25, 19), below_ceiling=10)
d('vent', X(Z25, 6), 13)

Z26 = section('Z2-6', 2, 20, 13, ceil=[(3, 4, 17)])   # a low beam just inside the door (tall room: it stands full height in the doorway)
d('backdoor', X(Z26, 1), 19, id='z26_z24', to='z24_z26', tight=True)
d('hide', X(Z26, 9), 19, kind='cupboard')    # behind the beam, ~2.3 s walk, before the passage door
d('beam', X(Z26, 3), 17, w=2, h=4)
d('door', X(Z26, 11), 19, id='passage_door')
d('checkpoint', X(Z26, 12), 19)
d('sprite', X(Z26, 13), 19, name='red_door')
d('upstairs', X(Z26, 16), 19, trip=1)

# ---------------------------------------------------------------- zone 3a
A1 = section('A1', 3, 20, 16)
d('arrival', X(A1, 2), 19, trip=1, zone=3, thing=(0, 19), thing_active=True)   # thing patched below
d('landmark', X(A1, 6), 19, kind='boot')
d('line', X(A1, 8), 19, id='lights_this_way')   # T: the first Lure
d('hush', X(A1, 11), 19)
d('lure', X(A1, 16), 18, mode='vanish', cord=26)
d('backdoor', X(A1, 19), 19, id='a1_a2', to='a2_a1')

A2 = section('A2', 3, 24, 14, floors=[(9, 13, 20)])
d('backdoor', X(A2, 1), 19, id='a2_a1', to='a1_a2')
d('tube', X(A2, 5), 14)
d('hide', X(A2, 15), 19, kind='pipe')        # its side of the water (it can't cross): follows you out of A3, lands here
d('water', X(A2, 9), 20, to_x=X(A2, 14))
# (The floor arm that used to be here is the Ribs' rule break now: Build 0.5.)
d('vent', X(A2, 19), 14)
d('spiders', X(A2, 19), 14, count=3)
d('landmark', X(A2, 20), 19, kind='pallet')
d('backdoor', X(A2, 22), 19, id='a2_a3', to='a3_a2')

A3 = section('A3', 3, 30, 11)
put(X(A3, 15), 19, 'W')
d('backdoor', X(A3, 1), 19, id='a3_a2', to='a2_a3')
d('hush', X(A3, 3), 19)
d('landmark', X(A3, 9), 19, kind='mannequin')
d('hide', X(A3, 6), 19, kind='shelf')
d('hide', X(A3, 25), 19, kind='cage')
d('tube', X(A3, 20), 11)
d('bgdoor', X(A3, 24), 18)
d('backdoor', X(A3, 28), 19, id='a3_a5', to='a5_a3')
A4 = section('A4', 3, 16, 3, floor=8, x0=X(A3, 14))
d('ladder', X(A4, 8), 8)
for row in range(9, 11):
    put(X(A4, 8), row, ';'); put(X(A4, 9), row, ';')
d('story', X(A4, 4), 8, kind='sleeping_bag')
d('worklight', X(A4, 11), 3, id='safe_alcove', pool=20, size=192, energy=0.8)
d('safe', X(A4, 0), 8, to_x=X(A4, 15))

A5 = section('A5', 3, 24, 12)
d('backdoor', X(A5, 1), 19, id='a5_a3', to='a3_a5')
d('line', X(A5, 8), 19, id='not_that_one')       # W: the second Lure
d('hide', X(A5, 5), 19, kind='tarp')
d('upstairs', X(A5, 12), 19, trip=2)
d('lure', X(A5, 14), 12, mode='real', cord=80)
d('sprite', X(A5, 17), 19, name='till_drawer')
d('lure', X(A5, 22), 12, mode='choice', cord=80)

# ---------------------------------------------------------------- zone 3b
C1 = section('C1', 3, 20, 16)
d('arrival', X(C1, 2), 19, trip=2, zone=3, thing=(0, 19), thing_active=True)
d('hush', X(C1, 7), 19)
d('vent', X(C1, 12), 16)
d('spiders', X(C1, 12), 16, count=2)
d('leg', X(C1, 12), 16)
d('hang', X(C1, 16), 16, name='pump_nozzle')
d('backdoor', X(C1, 19), 19, id='c1_f1', to='f1_c1')        # on into the flooded section

C2 = section('C2', 3, 22, 13)
d('backdoor', X(C2, 1), 19, id='c2_f5', to='f5_c2')         # back from the flooded section's far side
d('monitor', X(C2, 6), 19)
d('sprite', X(C2, 9), 19, name='red_door')
d('sprite', X(C2, 10), 19, name='valve_wheel', above_floor=30)
d('hush', X(C2, 11), 19)
d('vent', X(C2, 15), 13)
d('arm', X(C2, 15), 19)
d('hide', X(C2, 13), 19, kind='tarp')
d('backdoor', X(C2, 20), 19, id='c2_c3', to='c3_c2')

C3 = section('C3', 3, 30, 11)
d('backdoor', X(C3, 1), 19, id='c3_c2', to='c2_c3')
d('tube', X(C3, 7), 11)
d('bgdoor', X(C3, 10), 18)
d('landmark', X(C3, 19), 19, kind='trolley')
d('hide', X(C3, 24), 19, kind='cupboard')
d('hide', X(C3, 7), 19, kind='pallet')
d('tube', X(C3, 22), 11)
d('backdoor', X(C3, 28), 19, id='c3_c4', to='c4_c3')

C4 = section('C4', 3, 24, 14)
d('backdoor', X(C4, 1), 19, id='c4_c3', to='c3_c4')
d('water', X(C4, 3), 19, to_x=X(C4, 8))
d('cable', X(C4, 2), 19, to_x=X(C4, 7), above_floor=34, sag=6, creature=True)
d('hang', X(C4, 5), 14, name='pump_nozzle')
d('worklight', X(C4, 6), 14, id='z3b_light')
d('switch', X(C4, 9), 19, id='timed_door', kills='z3b_light')
d('sprite', X(C4, 11), 19, name='till_drawer')
d('door', X(C4, 14), 19, id='timed_door', open_seconds=7.0)
d('upstairs', X(C4, 20), 19, trip=3)

# ---------------------------------------------------------------- old zone 4
# (Build 0.5: zone 4 is rebuilt at the far end of the map. Its old columns stay
# solid rock so nothing after them moves.)
extend(4 * SEP + 20 + 24 + 30 + 30)

# A hidden test arena (no doors, never visited): a long 64 px corridor running
# into a big room, for the AI tests' distances. Not part of the game.
TEST = section('TEST', 3, 130, 11, ceil=[(0, 59, 16)])


# ---------------------------------------------------------------- zone 3b: the flooded section
# Between C1 and C2 (the doors are retargeted). The one place the torch rule
# breaks: light doesn't go through water, and something lives under it.
# F1 the Edge, F2 the Pool, F4 the Channel and F5 the Far Side are one long
# space (no rock between them); F3 the Pump Room is off the Pool, through a
# door on a shelf. Depths (flood.gd): the Pool's surface is at y 330: its
# floor (row 21, y 352) is waist deep (22 px), its shelves (row 20, y 336)
# ankle deep (6 px); the Edge (row 19, y 320) is dry. The Channel is full to
# its roof until the Pump Room lever drains it to y 324: chest deep (28 px).
def section_next(sid, zone, w, top, prev, **kw):
    assert prev['x1'] == width()
    extend(w)
    return section(sid, zone, w, top, x0=prev['x1'], **kw)


F1 = section('F1', 3, 14, 13, floors=[(10, 11, 20), (12, 13, 21)])
d('backdoor', X(F1, 1), 19, id='f1_c1', to='c1_f1')
d('checkpoint', X(F1, 3), 19)
d('hush', X(F1, 5), 19)
d('sign', X(F1, 8), 17, text='fuse box >')        # pointing into the water
d('landmark', X(F1, 6), 19, kind='bucket')
d('tube', X(F1, 4), 13)
F2 = section_next('F2', 3, 48, 13, F1, floor=21,
                  floors=[(8, 10, 20), (20, 22, 20), (33, 35, 20), (43, 47, 20)])
# The Channel's one dry spot: a pump housing in the middle, with a pocket of
# air above it (the roof steps up), so it's never more than ~5 s of wading.
F4 = section_next('F4', 3, 20, 18, F2, floor=21, floors=[(8, 8, 20), (9, 11, 19), (12, 12, 20)],
                  ceil=[(8, 12, 15)])
F5 = section_next('F5', 3, 14, 13, F4, floor=19, floors=[(0, 1, 21), (2, 3, 20)])
d('water_body', X(F1, 10), 20, id='pool', to_x=F2['x1'], surface=330)
d('water_body', F4['x0'], 21, id='channel', to_x=X(F5, 4), surface=324, full=288)
# Checkpoints in the water (fairness pass): a death never costs more than
# ~40 s. The Pool's 2nd and 3rd shelves, the Pump Room's ledge, the
# Channel's dry spot.
d('checkpoint', X(F2, 21), 20)
d('checkpoint', X(F2, 34), 20)
d('checkpoint', X(F4, 10), 19)
# The Pool: shelves to rest on, landmarks poking out of the black.
d('pipe', X(F2, 2), 20, to_x=X(F2, 7), above_floor=10)
d('sprite', X(F2, 9), 20, name='valve_wheel', above_floor=24)
d('flood_prop', X(F2, 15), 21, kind='fallen_shelf')
d('flood_prop', X(F2, 21), 20, kind='box_stack')
d('flood_prop', X(F2, 27), 21, kind='float_box', id='box_a')
d('flood_prop', X(F2, 30), 21, kind='crisp_packet')
d('pipe', X(F2, 32), 20, to_x=X(F2, 37), above_floor=26)
d('flood_prop', X(F2, 35), 20, kind='hivis', above_floor=30)   # snagged on the pipe
d('flood_prop', X(F2, 39), 21, kind='float_box', id='box_b')
d('flood_prop', X(F2, 24), 21, kind='sunk_torch')
d('backdoor', X(F2, 45), 20, id='f2_f3', to='f3_f2')
d('water_creature', X(F2, 40), 21)               # it lives out here, under the black
d('tube', X(F2, 12), 13)
d('tube', X(F2, 40), 13)
# The Channel: narrow, low, full until it's drained.
d('flood_prop', X(F4, 10), 21, kind='float_box', id='box_c')
# The Far Side: dry steps up, the door on to C2.
d('checkpoint', X(F5, 6), 19)
d('backdoor', X(F5, 11), 19, id='f5_c2', to='c2_f5')
# The Pump Room: waist deep, the lever just above the waterline.
F3 = section('F3', 3, 16, 13, floor=21, floors=[(0, 2, 20)])
d('backdoor', X(F3, 1), 20, id='f3_f2', to='f2_f3', look='metal')
d('water_body', F3['x0'], 20, id='pump', to_x=F3['x1'], surface=330)
d('flood_lever', X(F3, 10), 21, id='drain_channel')
d('checkpoint', X(F3, 2), 20)

# ---------------------------------------------------------------- zone 4: inside it
# Build 0.5. One continuous body, no doors: the Threshold (the last brick,
# being swallowed), the Throat (long, narrow, peristalsis, The Tunnel), the
# Ribs (a huge ribbed cavern, the arms come up through the floor), the Valves
# (sphincters on the breathing), the Squeeze (it closes in when unlit, the
# Thing behind you), the Warm Room (the end). Checkpoints: rooms 1, 3 and 5.
# The zone 4 painter (scenes/zone4) dresses each room by its id.
# Art pass 2: the rooms fill the frame (360 px tall screen). The Threshold is
# 144 px, the Throat, the Valves 224, the Ribs and the Warm Room 256. The
# Squeeze stays 80 on purpose: the folds and the Thing wedging in behind you
# need a tight passage, and the deep tissue around it fills the frame.
D1 = section('D1', 4, 26, 11, back=',')                       # brick, being swallowed
d('arrival', X(D1, 3), 19, trip=3, zone=4, thing=(0, 19), thing_active=False)
d('checkpoint', X(D1, 4), 19)
d('swallow_door', X(D1, 1), 19)                                # it closes behind you
D2 = section_next('D2', 4, 84, 6, D1)
d('squeeze', X(D2, 20), 19, to_x=X(D2, 56))                    # The Tunnel lives here
D3 = section_next('D3', 4, 76, 5, D2, floor=20)
d('checkpoint', X(D3, 3), 20)
d('arm', X(D3, 17), 20, floor=True)                            # the rule break: up through the floor
d('lure', X(D3, 27), 5, mode='bite', cord=200)
d('arm', X(D3, 38), 20, floor=True)
d('arm', X(D3, 58), 20, floor=True)
D4 = section_next('D4', 4, 66, 6, D3)
d('valve', X(D4, 10), 19, phase=0.0)
d('valve', X(D4, 21), 19, phase=0.33)
d('valve', X(D4, 32), 19, phase=0.66)
d('valve', X(D4, 44), 19, phase=0.0)
d('valve', X(D4, 55), 19, phase=0.5)
D5 = section_next('D5', 4, 84, 15, D4)
d('checkpoint', X(D5, 3), 19)
d('trigger', X(D5, 6), 19, event='climax', line='were_nearly_there')
d('closing', X(D5, 10), 19, to_x=X(D5, 19))
d('closing', X(D5, 24), 19, to_x=X(D5, 33))
d('closing', X(D5, 38), 19, to_x=X(D5, 47))
d('closing', X(D5, 52), 19, to_x=X(D5, 61))
d('closing', X(D5, 67), 19, to_x=X(D5, 76))
d('line', X(D5, 50), 19, id='follow_the_signs_last')          # T: the last sign
D6 = section_next('D6', 4, 46, 4, D5)
d('trigger', X(D6, 1), 19, event='last_stretch')
d('sign', X(D6, 7), 17, text='fuse box <')
d('trigger', X(D6, 9), 19, event='never_was', line='there_isnt')
d('trigger', X(D6, 34), 19, event='ending')
d('sprite', X(F3, 13), 21, name='valve_wheel', above_floor=40)
d('pipe', X(F3, 3), 21, to_x=X(F3, 15), below_ceiling=12)

extend(SEP)

# ---------------------------------------------------------------- the tape room
# Zone 2's side room off the hub (Z2-4's ajar door). Laid out after everything
# else so nothing else moves; an extra separator keeps it well clear of the
# rock past the Warm Room (the trip-3 Thing's spot). Same shape as the rooms
# past the lesson: a low beam just inside the door, a cupboard round it
# (~2.3 s walk, out of the doorway's sight), and at the far end the shelf
# with the camcorder (scenes/props/camcorder.gd).
extend(SEP)
Z27 = section('Z2-7', 2, 18, 14, ceil=[(3, 4, 17)])
# It's built out here, but it's OFF the hub: anything that spans a zone by x
# (the cold fading across zone 2) treats it as being at its door in Z2-4.
Z27['off'] = 'Z2-4'

d('backdoor', X(Z27, 1), 19, id='z27_z24', to='z24_z27', tight=True)
d('beam', X(Z27, 3), 17, w=2, h=4)
d('hide', X(Z27, 9), 19, kind='cupboard')
d('camcorder', X(Z27, 14), 19)
d('bggrate', X(Z27, 11), 17)
d('vent', X(Z27, 16), 14)
d('pipe', X(Z27, 5), 14, to_x=X(Z27, 17), below_ceiling=12)
extend(SEP)

# The Thing's spots per trip.
# Trip 3: it sleeps in the rock past the Warm Room, out of sight, until the
# Squeeze's climax brings it in behind you.
thing_spot = {'1': X(A3, 15), '2': X(C3, 15), '3': X(D6, 62)}
for i, line in enumerate(DECOR):
    if '"type": "arrival"' in line:
        trip = re.search(r'"trip": (\d+)', line).group(1)
        DECOR[i] = line.replace('"thing": Vector2i(0, 19)', '"thing": Vector2i(%d, 19)' % thing_spot[trip])

rows = [''.join(r) for r in grid]
assert all(len(r) == len(rows[0]) for r in rows)
assert len(rows) == ROWS

# Keep the shop/storeroom decor (rows <= 8, cols < 64) from the old list.
dm = re.search(r'const DECOR := \[\n(.*?)\n\]\n', src, re.S)
keep = []
for line in dm.group(1).split('\n'):
    mm = re.search(r'"cell": Vector2i\((\d+), (\d+)\)', line)
    if mm and int(mm.group(2)) <= 8 and int(mm.group(1)) < 64 and '"type": "hide"' not in line:
        keep.append(line.strip())

map_txt = 'const MAP := [\n' + '\n'.join('\t"%s",' % r for r in rows) + '\n]'
decor_txt = 'const DECOR := [\n\t# Shop and storeroom (Act 0).\n' + '\n'.join('\t' + k for k in keep) + \
    '\n\t# The underground: a network of short sections (round 2, phase 3).\n' + \
    '\n'.join('\t' + x + ',' for x in DECOR) + '\n]\n'
sec_txt = 'const SECTIONS := [\n' + '\n'.join(
    '\t{"id": "%s", "zone": %d, "x0": %d, "x1": %d, "floor": %d, "top": %d%s},' % (
        s['id'], s['zone'], s['x0'], s['x1'], s['floor'], s['top'],
        (', "off": "%s"' % s['off']) if s.get('off') else '') for s in SECTIONS) + '\n]\n'

src = src[:m.start()] + map_txt + src[m.end():]
dm = re.search(r'const DECOR := \[\n(.*?)\n\]\n', src, re.S)
src = src[:dm.start()] + decor_txt + src[dm.end():]
if 'const SECTIONS := [' in src:
    sm = re.search(r'const SECTIONS := \[\n(.*?)\n\]\n', src, re.S)
    src = src[:sm.start()] + sec_txt + src[sm.end():]
else:
    src = src.replace('const DECOR := [', sec_txt + '\n## Set dressing and encounters per cell (see the list above).\nconst DECOR := [', 1)
open(LEVEL, 'w').write(src)
print('map %dx%d, %d sections, %d decor' % (len(rows[0]), len(rows), len(SECTIONS), len(DECOR)))
for s in SECTIONS:
    print('  %-5s zone %d cols %4d-%4d (%2d wide) floor row %d' % (s['id'], s['zone'], s['x0'], s['x1'] - 1, s['x1'] - s['x0'], s['floor']))
