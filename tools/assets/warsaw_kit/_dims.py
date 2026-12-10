"""Shared dimensions of the Warsaw Bemowo kit (T-033): the Blender pieces and `make_layout.py`
(colliders in `layout.json`) both read these, so visuals and collision always match.
Metres; Blender X = Godot X, Blender +Y = Godot -Z, Z = up.
"""

FLOOR_H = 2.9                    # storey height

# 1970s prefab block ("wielka płyta"): long side along Blender Y.
TALL_W, TALL_L, TALL_FLOORS = 12.0, 34.0, 10
TALL_H = TALL_FLOORS * FLOOR_H + 0.9   # + roof parapet

# Underground car park under the modern block's plaza. The arena ground plane is y = 0, so the
# whole street level is raised to GROUND_H (terrain boxes with a hole for the car park and its
# two ramp trenches); the car park floor is the real ground.
POD_W, POD_L = 44.0, 22.0        # car park footprint (X, Blender Y)
POD_CLEAR = 3.8                  # car park clear height
POD_SLAB = 0.6                   # plaza slab over the car park
POD_TOP = POD_CLEAR + POD_SLAB   # street level
GROUND_H = POD_TOP
GATE_W = 8.0                     # trench / gate width (east and west walls)
TRENCH_L = 18.0                  # ramp length from street level down to the car park floor
PARAPET_H = 0.9
TOWER_W, TOWER_L, TOWER_FLOORS = 30.0, 11.0, 11   # tower over the podium's north half
TOWER_H = TOWER_FLOORS * FLOOR_H
PILLAR_R = 0.35
PILLAR_X = (-15.0, -5.0, 5.0, 15.0)   # car park columns, two rows beside the drive lane
PILLAR_ROW = 7.0                 # |Blender Y| of each pillar row from the podium centre

# Basketball court (flat) and hoops.
COURT_W, COURT_L = 15.0, 28.0

# Primary school (owner photos): brick ground floor, two white floors, drivable flat roof.
SCHOOL_W, SCHOOL_L = 48.0, 14.0  # footprint (X, Blender Y); park side = Blender +Y (north)
SCHOOL_FLOORS = 3
SCHOOL_ROOF = SCHOOL_FLOORS * FLOOR_H + 0.1   # roof deck level (8.8 m)
SCHOOL_RAMP_W = 6.0              # ramp lane along the north face, rising toward +X
SCHOOL_RAMP_X0, SCHOOL_RAMP_X1 = -22.0, 14.0  # low edge, top edge (x)
SCHOOL_LANDING_X1 = 24.0         # landing at roof height, x from RAMP_X1 to here
RAIL_H = 1.0
