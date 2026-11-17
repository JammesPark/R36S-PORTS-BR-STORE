"""Confere que o update geral inclui todos os temas sem impor opcionais."""
import json
import unittest
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]

class ThemeSyncTests(unittest.TestCase):
    def test_bundled_theme_sync_respects_user_installation(self):
        lua=(ROOT/"game/core/themes.lua").read_text(encoding="utf-8")
        self.assertIn('local function sync_bundled_installed_themes()',lua)
        self.assertIn('if love.filesystem.getInfo(dst .. "/theme.json", "file") then',lua)
        self.assertIn('and newer_version(newest.version, current.version)',lua)
        self.assertIn('love.filesystem.write(dst .. "/theme.json", newdata)',lua)
        self.assertIn('sync_bundled_installed_themes()\n  M.list',lua)
        # Dados individuais e extras nao podem ser apagados.
        self.assertNotIn('love.filesystem.remove(dst)',lua)
        self.assertNotIn('love.filesystem.remove(M.USER_DIR)',lua)
        # Antes de gravar versao, garante que todos os assets foram copiados.
        self.assertLess(lua.index('for _, name in ipairs(THEME_FILES)'),
                        lua.index('love.filesystem.write(dst .. "/theme.json", newdata)'))

    def test_all_base_themes_shipped_and_sith_bundle_in_package(self):
        script=(ROOT/".github/workflows/build.yml").read_text(encoding="utf-8")
        self.assertIn('cp -a theme_packages/forcesith/. game/theme_updates/forcesith/',script)
        self.assertIn('theme_updates/forcesith/theme.json',script)
        self.assertIn('theme_updates/forcesith/logo_header.png',script)
        for th in ("default","neongrid","wiiblue","pastel","forcejedi"):
            p=ROOT/"game/themes"/th/"theme.json"
            self.assertTrue(p.exists(),str(p))
        meta=json.loads((ROOT/"theme_packages/forcesith/theme.json").read_text())
        self.assertEqual(meta["version"],"1.0.11")

if __name__=="__main__":
    unittest.main()
