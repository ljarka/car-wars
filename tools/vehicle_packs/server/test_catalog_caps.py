"""T-052: the catalog a game gets depends on the pack caps it sends:
`python3 -m unittest test_catalog_caps` from this folder."""
import unittest

from admin_store import bc

MB = bc.MB
SMALL = {"id": "v9", "triangles": 59679, "materials": 18, "glb_bytes": 2 * MB, "texture_px": 1024, "size_bytes": MB}
BIG = {"id": "v13", "triangles": 185381, "materials": 20, "glb_bytes": 11 * MB, "texture_px": 1024, "size_bytes": 9 * MB}
NEW_GAME = "triangles=200000; glb_mb=14; materials=20; texture_px=2048; download_mb=18"


class CatalogCapsTest(unittest.TestCase):
    def test_old_games_without_header_get_only_small_packs(self):
        catalog = {"format": 1, "packs": [SMALL, BIG]}
        self.assertEqual([p["id"] for p in bc.filter_catalog(catalog, "")["packs"]], ["v9"])
        self.assertEqual([p["id"] for p in bc.filter_catalog(catalog, NEW_GAME)["packs"]], ["v9", "v13"])
        self.assertEqual([p["id"] for p in bc.filter_catalog(catalog, "triangles=lots")["packs"]], ["v9"])

    def test_min_game_per_pack(self):
        self.assertEqual(bc.min_game(SMALL), bc.GAME_CAPS[0][0])
        self.assertEqual(bc.min_game(BIG), "1.8.1")
        self.assertEqual(bc.min_game({**BIG, "triangles": 10 ** 7}), "")

    def test_current_caps_match_the_newest_row(self):
        newest = bc.GAME_CAPS[-1][1]
        self.assertEqual(newest["triangles"], bc.TUNING["packs.max_triangles"])
        self.assertEqual(bc.parse_caps(NEW_GAME), newest)


if __name__ == "__main__":
    unittest.main()
