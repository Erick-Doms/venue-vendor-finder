import os
import glob
from app.database import SessionLocal
from app.models import Venue, Vendor

BASE_URL = "http://127.0.0.1:8000/static"
STATIC_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "static")

def get_entity_id(entity):
    """Awtomatikong mangita sa saktong ID attribute bisan unsa pay ngalan."""
    for attr in ["id", "venue_id", "vendor_id", "code"]:
        if hasattr(entity, attr):
            val = getattr(entity, attr)
            if val is not None:
                return str(val)
    # Kon wala sa naandan, kuhaon ang first primary key column gikan sa database model
    try:
        from sqlalchemy import inspect
        pk_attrs = [key.name for key in inspect(entity.__class__).primary_key]
        if pk_attrs:
            return str(getattr(entity, pk_attrs[0]))
    except Exception:
        pass
    return None

def main():
    db = SessionLocal()
    try:
        # 1. Update Venues Image URLs
        venues = db.query(Venue).all()
        v_count = 0
        venues_folder = os.path.join(STATIC_DIR, "venues")
        
        # Susihon sab kon "Venues" ang ngalan sa folder (case-insensitive check)
        if not os.path.exists(venues_folder):
            alt = os.path.join(STATIC_DIR, "Venues")
            if os.path.exists(alt):
                venues_folder = alt

        for venue in venues:
            vid = get_entity_id(venue)
            if not vid:
                continue

            # Pangitaon kon naay motugma (pananglitan: VN001.png, VN001.jpg, 1.png, etc.)
            pattern = os.path.join(venues_folder, f"{vid}.*")
            matches = glob.glob(pattern)
            if matches:
                filename = os.path.basename(matches[0])
                venue.image_url = f"{BASE_URL}/venues/{filename}"
                v_count += 1

        # 2. Update Vendors Image URLs
        vendors = db.query(Vendor).all()
        vd_count = 0
        vendors_folder = os.path.join(STATIC_DIR, "vendors")
        
        # Susihon sab kon "Vendors" ang folder
        if not os.path.exists(vendors_folder):
            alt = os.path.join(STATIC_DIR, "Vendors")
            if os.path.exists(alt):
                vendors_folder = alt

        for vendor in vendors:
            vid = get_entity_id(vendor)
            if not vid:
                continue

            # Pangitaon kon naay motugma (pananglitan: VD008.png, VD008.jpg, etc.)
            pattern = os.path.join(vendors_folder, f"{vid}.*")
            matches = glob.glob(pattern)
            if matches:
                filename = os.path.basename(matches[0])
                vendor.image_url = f"{BASE_URL}/vendors/{filename}"
                vd_count += 1

        db.commit()
        print(f"🎉 SUCCESS! Na-update ang {v_count} ka Venues ug {vd_count} ka Vendors sa database!")

    except Exception as e:
        db.rollback()
        print(f"❌ Error pag-update: {e}")
    finally:
        db.close()

if __name__ == "__main__":
    main()