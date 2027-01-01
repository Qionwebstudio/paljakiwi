# VfxSmith "Level up" 시트(MIT, 176×138칸, 9열, 97장, 30fps)에서 사람 모양 잔상을 지우고 빈 끝 장면을 잘라 게임용으로 만든다.
# 쓰는 법: python tools/art/level_up.py   (저장소 루트에서)
import numpy as np
from PIL import Image
S, O = "ArtConcepts/2027-01-01_레벨업이펙트/원본-level-up.png", "PaljakiwiLove/assets/art/fx/level-up.png"
W, H, COLS, ROWS = 176, 138, 9, 10                    # 열 줄(90장)까지만: 그 뒤는 잔상뿐이다
a = np.asarray(Image.open(S).convert("RGBA")).copy()[:H * ROWS]
for f in range(33, COLS * ROWS):
    c = a[f // COLS * H:f // COLS * H + H, f % COLS * W:f % COLS * W + W]
    k = max(0, (37 - f) / 4)                          # 33~36장: 빛기둥 밑동과 함께 서서히, 37장부터는 없음
    c[72:118, 70:108, 3] = (c[72:118, 70:108, 3] * k).astype("uint8")
a[a[..., 3] == 0] = 0
Image.fromarray(a, "RGBA").save(O, optimize=True); print(a.shape)
