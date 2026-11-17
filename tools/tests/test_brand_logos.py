"""Regressao: marcas oficiais nunca recortadas nem ampliadas fora da tela."""
import importlib.util
import shutil
import tempfile
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
VARIANTS = {
    "logo_header.png": (46, 32),
    "logo_menu.png": (218, 74),
    "logo_about.png": (132, 62),
    "logo_splash.png": (252, 170),
}

class BrandLogoTests(unittest.TestCase):
    def test_generated_assets_safe_margins_and_no_stretch(self):
        spec = importlib.util.spec_from_file_location(
            "brand_generator", ROOT/"tools"/"make_brand_logos.py")
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root/"tools"/"brand").mkdir(parents=True)
            (root/"r36sportsbrstore").mkdir()
            shutil.copy2(ROOT/"tools"/"brand"/"logo_oficial_cloud.webp",
                         root/"tools"/"brand"/"logo_oficial_cloud.webp")
            images = mod.build(root)
            self.assertEqual(set(images), set(VARIANTS))
            for filename, size in VARIANTS.items():
                image = images[filename]
                self.assertEqual(image.size, size)
                self.assertEqual(image.mode, "RGBA")
                bbox = image.getchannel("A").getbbox()
                self.assertIsNotNone(bbox, filename)
                # O antigo header tinha bbox y=0..32, com halo visivelmente cortado.
                self.assertGreaterEqual(bbox[0], 2, filename)
                self.assertGreaterEqual(bbox[1], 2, filename)
                self.assertLessEqual(bbox[2], image.width-2, filename)
                self.assertLessEqual(bbox[3], image.height-2, filename)
                data = (root/"game"/"assets"/"logo"/filename).read_bytes()
                for theme in ("default","neongrid","wiiblue","pastel","forcejedi"):
                    self.assertEqual(data,
                        (root/"game"/"themes"/theme/filename).read_bytes())
                for theme in ("forcejedi","forcesith"):
                    self.assertEqual(data,
                        (root/"theme_packages"/theme/filename).read_bytes())
            launcher = Image.open(root/"r36sportsbrstore"/"logo.png")
            self.assertEqual(launcher.size, (128,128))
            bbox=launcher.getchannel("A").getbbox()
            self.assertTrue(4 <= bbox[0] < bbox[2] <= 124)
            self.assertTrue(4 <= bbox[1] < bbox[3] <= 124)
            self.assertFalse((root/"game"/"assets"/"logo"/"dev_logo.png").exists())

    def test_lua_prevents_theme_scaling_cuts(self):
        lua = (ROOT/"game"/"ui"/"gfx.lua").read_text(encoding="utf-8")
        self.assertIn('if variant == "header" then', lua)
        self.assertIn('(bottom - y - 2) / img:getHeight()', lua)
        self.assertIn('elseif variant == "menu" then', lua)
        self.assertIn('elseif variant == "about" then', lua)
        about=(ROOT/"game/ui/screens/about.lua").read_text(encoding="utf-8")
        self.assertIn('G.logo(26, 66, "about", 1.04)',about)
        self.assertLess(26+132*1.04,168)
        self.assertLess(66+62*1.04,146)
        flag=Image.open(ROOT/"tools/brand/logo_oficial_cloud.webp").convert("RGBA")
        alternative=Image.open(ROOT/"tools/brand/logo_alternativa_sem_bandeira.webp").convert("RGBA")
        self.assertGreater(flag.width,400)
        self.assertEqual(flag.getchannel("A").getextrema(),(0,255))
        self.assertNotEqual(flag.tobytes(),alternative.tobytes())
        self.assertIn('(84 - y) / img:getHeight()', lua)
        self.assertIn('elseif variant == "splash" then', lua)
        self.assertIn('(142 - y) / img:getHeight()', lua)
        # Valores dos temas que causavam o corte na borda inferior do header.
        y, image_h = 4, 32
        scale = min(1.3, (39-y-2)/image_h)
        self.assertLess(y + image_h*scale, 40)
        # Menu: logo termina antes da versao que comeca em y=86.
        scale = min(1.5,(84-6)/74)
        self.assertLessEqual(6+74*scale,84)

    def test_force_preview_reuses_brand_header_asset(self):
        script=(ROOT/"tools"/"render_force_v4.py").read_text(encoding="utf-8")
        self.assertIn('ROOT/"game/assets/logo/logo_header.png"',script)
        self.assertIn('await logo.decode()',script)

if __name__=="__main__":
    unittest.main()
