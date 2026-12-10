"""Package high resolution variants without changing approved legacy assets."""
import io
import sys
import zipfile
from make_brand_logos import official_art, fit, VARIANTS

art = official_art()
with zipfile.ZipFile(sys.argv[1], "a", compression=zipfile.ZIP_DEFLATED) as archive:
    for name, (w,h,p) in VARIANTS.items():
        if name == "logo_splash_hd.png":
            continue
        image = fit(art,w*3,h*3,p*3)
        assert image.size == (w*3,h*3)
        assert image.mode == "RGBA"
        assert image.getchannel("A").getextrema() == (0,255)
        data = io.BytesIO()
        image.save(data,format="PNG",optimize=True)
        archive.writestr("assets/logo/hd/"+name,data.getvalue())
