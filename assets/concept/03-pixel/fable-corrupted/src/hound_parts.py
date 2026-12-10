"""사냥개 동쪽을 이루는 조각(글자 격자). build.py가 읽는다. 좌표는 32칸의 (x, y), 글자 → 색은 PAL(시트를 마친 뒤의 recolour 전 색). '.'는 투명.
달리기와 공격의 몸(머리·갈기·가시 셋·몸통)은 그림 하나다: 생성 달리기 첫 장의 몸을 옮겨 적고 가시 셋을 붙였다. 장마다 다른 것은 다리와 꼬리뿐이고 몸은 픽셀 단위로만 움직인다."""

PAL = {"k": "#19100f", "u": "#4a3550", "v": "#5f4468", "w": "#7a5a82", "x": "#9a7ba0",  # outline, mane, coat, lit coat
       "b": "#a39c8c", "c": "#d8d2c0", "d": "#efe8d6", "i": "#a9c04e", "J": "#dce87a",  # bone, eyes
       "r": "#5c1010"}  # the open mouth

#               1234567890123456789012345678901
BODY_E = (1, 13, [".......................k......",
                  "...................d.kuvk.....",
                  "....................dukvk.....",
                  "...................kbuwxk.....",
                  "................d.kuuucvxw....",
                  ".................duuuucwkxuu..",
                  "................kbuuuuxxxkkk..",
                  ".............d.kuuuuuuuxxJxk..",
                  "..............dkuuuuuuwcxxcck.",
                  "........kkkkkkbuuuuuuucccxccck",
                  ".......vvvvvvvvuuuuuuukbcccck.",
                  ".......uvvvvvvvvuuuuuuwkkkdkk.",
                  ".......kvvvvvvvvvvuuuvk......."])  # rows 13-25; the belly line (row 26) belongs to the legs

# the jaw dropped for the bite: over the head's last two rows, in the body's own coordinates
JAW_E = (23, 22, ["cccxccck",
                  "kdrrrdk.",
                  ".krrrk..",
                  ".kbcdck.",
                  "..kkkk.."])

# rows from 26 down (they move with the body), one drawing per gallop column
LEGS_E = [
    [".....kkvvvvvkkkkkuuvvvkk......",  # 0 stretched out in the air
     "...kkvvvvvkk....kkuuvvvvkk....",
     "..kvvvvkkkuuk.....kkuukvvvvk..",
     ".kwvukk.kuukk.......kkuukkvwk.",
     "..kkk...kkk...........kkk.kkk."],
    [".....kvvvvvvkkkkkkuvvvvk......",  # 1 the front feet land
     "....kvvvvkuuk....kuukvvvk.....",
     "...kvvukkkuuk....kuuk.kvvk....",
     "...kwuk..kuuk.....kuuk.kvvk...",
     "....kk....kk......kuuk.kvwk...",
     "...................kk...kkk..."],
    [".......kvvvvvkkkkkuvvvvk......",  # 2 over the front feet, the hind legs swing in
     "......kvvvvkuuk..kuukvvk......",
     "......kvvkkuuk...kuukvvk......",
     ".......kvvkkukk.kuuk.kvwk.....",
     "........kkwk.....kkk..kkk....."],
    ["........kvvvvvkkkuvvvvk.......",  # 3 gathered under the belly
     "........kvvvvuuk.kvvukk.......",
     ".........kvvvkuukvvukk........",
     "..........kvvkkvvukuk.........",
     "..........kvwkkwkkkk.........."],
    [".......kvvvvvkkkkkkuvvvk......",  # 4 the hind feet stand, the front lifts
     "........kvvvukk....kuvvvk.....",
     ".......kuuvvvk.....kukkvvk....",
     "......kuukkvvk......kkkvwk....",
     "......kuk..kvvk.......kkk.....",
     "......kkk..kkkk..............."],
    ["......kvvvvvkkkkkkuvvvvk......",  # 5 push off
     ".....kvvvvkkk....kkuuvvvk.....",
     "....kvvvkuuk.......kuukvvvk...",
     "...kvvukkuuk........kkkkvwk...",
     "...kvukkuuk............kkk....",
     "...kkk..kkk..................."]]
GALLOP_DY = [-1, 0, 1, 1, 0, 0]

# the crouch before the leap: the same body in three pieces by x (rump with the tail, loin, front), each lower by whole pixels, so the rump stays
# up; (the pieces' dy, the rows from 26 down in the 32 cell)
CUTS_E = (12, 15)  # the first x of the loin and of the front
CROUCH_E = [((0, 1, 1), [".......kvvvvv.................",
                         ".......kvvvvvkkkkkuvvvvk......",
                         ".......kvvvkuuk..kuukvvk......",
                         "........kvvkkuk..kuukvvk......",
                         "........kvvwkkk..kukkvvwk.....",
                         "........kkkkk....kkkkkkkk....."]),
            ((1, 2, 3), ["..............................",
                         "......kvvvvv..................",
                         "......kvvvvvvkk...............",
                         "......kvvvvkuukkkkkuvvvvkk....",
                         ".......kvvvwkuk.kuuukvvvvwk...",
                         "........kkkkkk...kkkkkkkkkk..."]),
            ((1, 2, 4), ["..............................",
                         "......kvvvvv..................",
                         "......kvvvvvvk................",
                         "......kvvvvkuukk..............",
                         ".......kvvvwkuukkkuuvvvvvwk...",
                         "........kkkkkkk.kkkkkkkkkkk..."])]
STAND_E = [".......kvvvvvkkkkkuvvvvk......",
           ".......kvvvkuuk..kuukvvk......",
           "........kvvkkuk..kuukvvk......",
           "........kvvwkkk..kukkvvwk.....",
           "........kkkkk....kkkkkkkk....."]

# the tail: one drawing, its outer half (x 1-4) one pixel up or down
TAIL_E = (1, 21, ["..kkkk...",
                  ".kvvvvkkk",
                  "kuvvvvvvv",
                  ".kuuvvvuu",
                  "..kkuukk.",
                  "....kk..."])
TAIL_DY = [-1, -1, 0, 1, 1, 0]

# the standing picture's mane: two more spikes down its back (the picture had room for one), the same three as BODY_E
REST_SPIKES_E = (13, 10, ["....d..",
                          ".....d.",
                          "....b..",
                          ".......",
                          ".d.....",
                          "..d....",
                          "..b....",
                          ".......",
                          ".......",
                          "dk.....",
                          ".d.....",
                          ".b....."])

# south: the legs under the body cut from the first gallop frame (rows from 27, x from 10), and the tail behind it
LEGS_S = [[".kvk....kvk.", ".kvk....kvk.", "kwwk....kwwk", ".kk......kk."],
          [".kvkk..kkvk.", "kwvk....kvwk", ".kk......kk."],
          [".kvwk..kwvk.", "..kk....kk.."],
          ["..kwk..kwk..", "...k....k..."],
          ["..kvk..kvk..", "..kwwkkwwk..", "...kk..kk..."],
          ["..kvk..kvk..", "..kvk..kvk..", ".kwwk..kwwk.", "..kk....kk.."]]
GALLOP_DY_S = [0, 1, 2, 2, 1, 0]
TAIL_S = (19, 14, ["....kk", "...kvwk", "..kvvk", ".kuvk.", "kuuk..", "kuk..."])
JAW_S = (13, 23, ["bckccc", "kdrrdk", "krrrrk", ".kcck.", "..kk.."])  # the bite, over the muzzle of the gallop's body
