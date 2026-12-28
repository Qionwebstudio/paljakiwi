using System;

namespace Paljakiwi
{
    // ── 간지(천간·지지) 기본 표와 명식 계산(순수 C#, UnityEngine 미참조). 천명록 DefenseRun에서 옮겨 왔다.
    //    명식 카드 = 60갑자 번호 0..59(甲子 = 0). 천간 = card % 10, 지지 = card % 12.
    //    표와 지지 관계는 전통에서 가져왔고, 공명·음양 전환·리롤은 천명록이 만든 게임 개념이다(docs/SAJU.md). ──
    public static class Ganji
    {
        public const string Stems = "甲乙丙丁戊己庚辛壬癸", Branches = "子丑寅卯辰巳午未申酉戌亥";
        public const string StemNames = "갑을병정무기경신임계", BranchNames = "자축인묘진사오미신유술해";
        public const string ElementNames = "목화토금수", ElementHanja = "木火土金水";
        public static readonly string[] AnimalNames = { "쥐", "소", "호랑이", "토끼", "용", "뱀", "말", "양", "원숭이", "닭", "개", "돼지" };
        // 그림 파일 이름(Resources/Art/<단계>/<id>.png)
        public static readonly string[] AnimalIds = { "rat", "ox", "tiger", "rabbit", "dragon", "snake", "horse", "goat", "monkey", "rooster", "dog", "pig" };
        // 지지 오행(0 목, 1 화, 2 토, 3 금, 4 수)
        public static readonly int[] BranchElements = { 4, 2, 0, 0, 2, 1, 1, 2, 3, 3, 2, 4 };
        // 같은 오행의 반대 음양 지지: 子↔亥, 丑↔辰, 寅↔卯, 巳↔午, 未↔戌, 申↔酉 (음양 전환에 쓴다)
        public static readonly int[] OppositeBranch = { 11, 4, 3, 2, 1, 6, 5, 10, 9, 8, 7, 0 };

        // 지지 관계(전통)
        // 삼합: 亥卯未 목, 寅午戌 화, 巳酉丑 금, 申子辰 수 / 방합: 寅卯辰 봄, 巳午未 여름, 申酉戌 가을, 亥子丑 겨울
        public static readonly int[][] Trios = { new[] { 11, 3, 7 }, new[] { 2, 6, 10 }, new[] { 5, 9, 1 }, new[] { 8, 0, 4 } };
        public static readonly int[][] Seasons = { new[] { 2, 3, 4 }, new[] { 5, 6, 7 }, new[] { 8, 9, 10 }, new[] { 11, 0, 1 } };
        // 충: 정반대 글자(6칸 차이) / 자형: 辰辰·午午·酉酉·亥亥
        public static readonly int[] SelfPunishBranches = { 4, 6, 9, 11 };

        public static int Stem(int card) => card % 10;
        public static int Branch(int card) => card % 12;
        public static int StemElement(int card) => Stem(card) / 2;
        public static int BranchElement(int card) => BranchElements[Branch(card)];
        public static bool IsYang(int card) => Stem(card) % 2 == 0;   // 60갑자는 천간·지지 음양이 항상 같다
        // 천간·지지 번호 → 60갑자 번호
        public static int Index(int stem, int branch) => ((6 * stem - 5 * branch) % 60 + 60) % 60;
        public static string Name(int card) => $"{Stems[Stem(card)]}{Branches[Branch(card)]}";

        // 공명(게임 개념): 한 기둥의 천간·지지 오행이 같다(예: 壬子 수·수)
        public static bool Resonates(int card) => StemElement(card) == BranchElements[Branch(card)];

        // 명식 네 기둥: 60갑자에서 독립 균등 추첨
        public static int[] Deal(Func<int, int> draw)
        {
            var hand = new int[4];
            for (int i = 0; i < 4; i++) hand[i] = draw(60);
            return hand;
        }

        // 음양 전환(게임 개념): 천간 음양을 뒤집고 지지를 같은 오행의 반대 음양으로 바꾼다. 공명 여부는 그대로다.
        public static int Flip(int card)
        {
            int stem = Stem(card) ^ 1, branch = OppositeBranch[Branch(card)];
            for (int candidate = stem; candidate < 60; candidate += 10)
                if (Branch(candidate) == branch) return candidate;
            return card;
        }

        // 지지별 공명 기둥 수(길이 12). 천명록 소환: 같은 동물 공명 1·2·3·4개 → 새끼·성체·왕·영수
        public static int[] ResonanceCounts(int[] hand)
        {
            var counts = new int[12];
            foreach (int card in hand) if (Resonates(card)) counts[Branch(card)]++;
            return counts;
        }

        public static bool Clash(int a, int b) => (Branch(a) - Branch(b) + 12) % 12 == 6;
        public static bool SelfPunish(int a, int b) => Branch(a) == Branch(b) && Array.IndexOf(SelfPunishBranches, Branch(a)) >= 0;

        // 네 기둥 지지에 삼합(0–3)·방합(4–7)이 있으면 그 번호, 없으면 -1
        public static int Combo(int[] hand)
        {
            for (int i = 0; i < 8; i++)
            {
                var group = i < 4 ? Trios[i] : Seasons[i - 4];
                bool all = true;
                foreach (int b in group) if (Array.FindIndex(hand, card => Branch(card) == b) < 0) { all = false; break; }
                if (all) return i;
            }
            return -1;
        }
    }
}
