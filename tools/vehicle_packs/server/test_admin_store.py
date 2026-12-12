"""Unit tests of the admin panel's pack store (T-051): `python3 -m unittest test_admin_store`
from this folder (no Pillow needed; pictures are not rendered here)."""
import json
import struct
import tempfile
import unittest
from pathlib import Path

import admin_store
from admin_store import Store, bc


def tiny_glb(triangles: int = 1) -> bytes:
    gltf = {"asset": {"version": "2.0"}, "meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}],
            "accessors": [{"count": 3 * triangles, "componentType": 5126, "type": "VEC3"}]}
    js = json.dumps(gltf).encode()
    js += b" " * (-len(js) % 4)
    return b"glTF" + struct.pack("<II", 2, 12 + 8 + len(js)) + struct.pack("<I", len(js)) + b"JSON" + js


class StoreTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.data = Path(self.tmp.name)
        self.store = Store(self.data)

    def tearDown(self):
        self.tmp.cleanup()

    def manifest(self, area: str, pid: str) -> dict:
        return json.loads((self.data / admin_store.AREAS[area] / pid / "manifest.json").read_text())

    def test_upload_new_car_takes_base_physics_and_waits(self):
        info = self.store.upload("fiat", tiny_glb(), name="Fiat 126p", base="viper", special="spc:twin_plasma")
        self.assertEqual(info["area"], "staging")
        self.assertEqual(info["problems"], [])
        m = self.manifest("staging", "fiat")
        self.assertEqual((m["name"], m["version"], m["base"]), ("Fiat 126p", 1, "viper"))
        self.assertEqual(m["physics"]["mass_kg"], bc.TUNING["vehicles.viper.mass_kg"])
        self.assertEqual(self.store.served(), {})

    def test_publish_then_new_model_keeps_manifest_and_bumps_version(self):
        self.store.upload("fiat", tiny_glb(), name="Fiat", base="viper", special="spc:twin_plasma")
        self.store.publish("fiat")
        self.assertTrue((self.data / "packs-src/fiat/model.glb").is_file())
        self.assertFalse((self.data / "staging/fiat").exists())
        self.store.upload("fiat", tiny_glb(2))
        m = self.manifest("staging", "fiat")
        self.assertEqual((m["version"], m["special"], m["base"]), (2, "spc:twin_plasma", "viper"))
        self.store.publish("fiat")
        self.assertEqual(self.manifest("live", "fiat")["version"], 2)
        self.assertEqual(len(list((self.data / "trash").iterdir())), 1, "old live copy kept in trash")

    def test_publish_refuses_problems_and_same_version(self):
        self.store.upload("big", tiny_glb(bc.TUNING["packs.max_triangles"] + 1), name="Big", base="bruiser")
        with self.assertRaisesRegex(ValueError, "triangles"):
            self.store.publish("big")
        self.store.upload("fiat", tiny_glb(), name="Fiat", base="bruiser")
        self.store.publish("fiat")
        self.store.unpublish("fiat")
        (self.data / "packs-src/fiat").mkdir(parents=True)
        (self.data / "packs-src/fiat/manifest.json").write_text(json.dumps(self.manifest("staging", "fiat")))
        with self.assertRaisesRegex(ValueError, "nie jest wyższa"):
            self.store.publish("fiat")

    def test_unpublish_delete_and_bad_input(self):
        self.store.upload("fiat", tiny_glb(), name="Fiat", base="bruiser")
        self.store.publish("fiat")
        self.store.unpublish("fiat")
        self.assertTrue((self.data / "staging/fiat").is_dir())
        self.store.delete("staging", "fiat")
        self.assertEqual([p.name.split("-v")[0] for p in (self.data / "trash").iterdir()], ["staging-fiat"])
        self.assertEqual(self.store.packs(), [])
        for bad in (lambda: self.store.delete("live", "../x"), lambda: self.store.folder("public", "a"),
                    lambda: self.store.upload("x", b"PK..", name="X", base="bruiser"),
                    lambda: self.store.upload("x", tiny_glb(), name="X", base="tank")):
            with self.assertRaises(ValueError):
                bad()

    def test_set_thumb_writes_png_into_the_pack(self):
        self.store.upload("fiat", tiny_glb(), name="Fiat", base="bruiser")
        png = bc.PNG_SIGNATURE + b"rest"
        self.store.set_thumb("staging", "fiat", png)
        self.assertEqual((self.data / "staging/fiat/thumb.png").read_bytes(), png)
        self.assertEqual(self.store.thumb("staging", "fiat"), png)
        with self.assertRaises(ValueError):
            self.store.set_thumb("staging", "fiat", b"GIF89a")


if __name__ == "__main__":
    unittest.main()
